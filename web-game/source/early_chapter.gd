extends RefCounted

const MineScenery = preload("res://mine_run_scenery.gd")
const CargoScenery = preload("res://cargo_crossing_scenery.gd")

# Early-chapter prototypes infer restored geometry from the existing objective stage.
static func configure(level) -> void:
	level.set_meta("early_chapter", {"pending_wave": [], "board": false, "mine_age": 0.0, "sealed_age": 0.0,
		"miners": [], "armed": level.boss_health <= 0})
	match level.room["id"]:
		"01-3":
			MineScenery.configure(level)
			var state: Dictionary = level.get_meta("early_chapter")
			for member in range(3):
				var miner: Sprite2D = level._prop("CHR_MINER", Vector2(895 + member * 31, 590), Vector2(48, 80))
				miner.visible = level.objective > 0
				state["miners"].append(miner)
			level.combat.drop_supply(Vector2(869, 402), level.combat.Supply.CHARGE)
		"02-1":
			level._deck(610, 645, 555, true)
			level._prop("ENV_CRATE", Vector2(628, 590), Vector2(39, 35))
			level._deck(835, 930, 480, true)
		"02-3A":
			level._deck(1420, 1840, 482, true)
			if level.objective >= 2:
				open_pump_bridge(level)


static func open_pump_bridge(level) -> void:
	var state: Dictionary = level.get_meta("early_chapter")
	if state["board"]:
		return
	state["board"] = true
	level._deck(1120, 1294, 560, true)


static func after_objective(level) -> void:
	if level.room["id"] == "02-3A" and level.objective == 2:
		open_pump_bridge(level)
		level._save_middle_checkpoint()
		level.radio_key = "EARLY_PUMP_BRIDGE"


static func deploy_wave(level, step: int) -> bool:
	if level.room["id"] != "02-1" or step != 1 or level.objective >= 2:
		return false
	var wave: Array = level.Route.WAVES["02-1"][0][2]
	level.combat.deploy(wave.slice(0, 1), true, step)
	var state: Dictionary = level.get_meta("early_chapter")
	state["pending_wave"] = wave.slice(1)
	level.radio_key = "EARLY_SCATTER_TRIAL"
	return true


static func tick(level, delta: float) -> void:
	var state: Dictionary = level.get_meta("early_chapter")
	if not state["pending_wave"].is_empty() and level.combat.required_enemies() == 0:
		level.combat.deploy(state["pending_wave"], true, 1)
		state["pending_wave"] = []
		level.radio_key = "EARLY_SCATTER_FOLLOWUP"
	if level.room["id"] == "02-4" and level.objective == level.room["tasks"].size():
		state["sealed_age"] = minf(1.0, state["sealed_age"] + delta)
	if level.room["id"] == "01-3":
		state["mine_age"] += delta if level.objective > 0 else 0.0
		var distance := minf(260, state["mine_age"] * 120.0)
		for member in state["miners"].size():
			var miner: Sprite2D = state["miners"][member]
			miner.position.x = 895 + member * 31 + distance
			miner.visible = level.objective > 0


static func hazard_off(level, hazard: Array) -> bool:
	return level.room["id"] == "02-2" and level.objective >= 1 and hazard[1] == &"surge"


static func draw(level) -> void:
	var art: Node2D = level.hazards
	var mint := Color("#9ce7d9")
	match level.room["id"]:
		"01-2":
			CargoScenery.draw(level)
		"01-3":
			MineScenery.draw(level)
		"01-4":
			for tread: Vector3 in level.room["one_way_ledges"]:
				if tread.x < 2000:
					art.draw_line(Vector2(tread.x + 8, tread.z - 2), Vector2(tread.y - 8, tread.z - 2), Color("#f3bd75"), 2)
		"02-2":
			var window := Rect2(720, 240, 260, 178)
			art.draw_rect(window, Color("#123649"))
			art.draw_rect(window, Color("#6c96a4"), false, 5)
			for column in range(4):
				var pane := Rect2(750 + column * 53, 309, 28, 64)
				if level.objective > 0:
					art.draw_rect(pane, Color("#42737e"))
				art.draw_rect(pane, Color("#386274"), false, 3)
			art.draw_line(Vector2(724, 281), Vector2(976, 281), Color("#83b9ca"), 3)
			var gallery := Rect2(1295, 248, 482, 172)
			art.draw_rect(gallery, Color("#112b3b45"))
			art.draw_rect(gallery, Color("#50778365"), false, 2)
			for x in [1415.0, 1536.0, 1657.0]:
				art.draw_line(Vector2(x, 252), Vector2(x, 416), Color("#365e6b88"), 3)
			for tread: Vector3 in level.room["one_way_ledges"]:
				art.draw_line(Vector2(tread.x + 6, tread.z - 2), Vector2(tread.y - 6, tread.z - 2), mint, 3)
		"02-3A":
			var ink := Color("#243b49")
			var points: Array[Vector2] = [Vector2(333, 526), Vector2(795, 418), Vector2(1530, 418), Vector2(1740, 418)]
			for i in points.size():
				var state := mint if level.objective > i else ink
				art.draw_line(points[i] - Vector2(13, 0), points[i] + Vector2(13, 0), state, 4)
			if level.objective < 2:
				art.draw_line(Vector2(1120, 375), Vector2(1294, 375), Color("#607482"), 8)
				art.draw_dashed_line(Vector2(1207, 388), Vector2(1207, 548), Color(mint, .4), 2, 10)
			else:
				art.draw_line(Vector2(1120, 557), Vector2(1294, 557), mint, 4)
			art.draw_string(ThemeDB.fallback_font, Vector2(1420, 371), level.tr("EARLY_PUMP_STATUS") % mini(level.objective, 4), HORIZONTAL_ALIGNMENT_LEFT, 430, 16, mint)

		"02-4":
			var sealed: float = level.get_meta("early_chapter")["sealed_age"]
			var pipe := Color("#52626e").lerp(mint, sealed)
			var terminal: Vector2 = level.room["tasks"].back()[0]
			art.draw_polyline(PackedVector2Array([terminal + Vector2(-103, -8), terminal + Vector2(-103, -40),
				terminal + Vector2(-48, -40), terminal + Vector2(-48, -8)]), pipe, 5, true)
	if level.boss_health == 0 and level.room.has("victory_gate"):
		var gap: Vector2 = level.floor_gaps[0]
		for bank in [gap.x - 6.0, gap.y + 6.0]:
			art.draw_line(Vector2(bank, 570), Vector2(bank, 588), mint, 3, true)
		for tread: Vector3 in level.room["one_way_ledges"]:
			if tread.y > gap.x and tread.x < gap.y:
				art.draw_line(Vector2(tread.x + 8, tread.z - 2), Vector2(tread.y - 8, tread.z - 2), mint, 2)
