extends RefCounted

const ROCK := preload("res://art/ENV_ROCK.png")
const PIPE := preload("res://art/ENV_PIPE.png")
const SAFE := Color("#9ce7d9")
const DIM := Color("#526a7b")


static func configure(level) -> void:
	var back := Node2D.new()
	back.name = "MineRunBackdrop"
	var exit_x: float = level.exit_point.x
	var gaps: Array = level.room.get("gaps", [])
	var rescue: Vector2 = level.room["tasks"].back()[0]
	back.draw.connect(func() -> void: _draw_backdrop(back, exit_x, gaps, rescue))
	level.world.add_child(back)
	level.world.move_child(back, 0)


static func _draw_backdrop(back: Node2D, exit_x: float, gaps: Array, rescue: Vector2) -> void:
	var face := PackedVector2Array([Vector2(0, 196), Vector2(324, 196), Vector2(424, 240),
		Vector2(392, 307), Vector2(462, 365), Vector2(363, 413), Vector2(185, 386), Vector2(90, 430), Vector2(0, 409)])
	back.draw_colored_polygon(face, Color("#1d2934e0"))
	back.draw_polyline(face, Color("#526574"), 3, true)
	back.draw_line(Vector2(76, 277), Vector2(306, 239), Color("#84929d66"), 3, true)
	back.draw_line(Vector2(145, 344), Vector2(344, 300), Color("#84929d55"), 2, true)
	var rock_tint := Color("#84969fc0")
	for at: Vector2 in [Vector2(118, 337), Vector2(392, 298), Vector2(1118, 291), Vector2(1360, 320)]:
		back.draw_texture_rect(ROCK, Rect2(at - Vector2(128, 112), Vector2(256, 224)), false, rock_tint)
	for x in [208.0, 450.0, 1122.0, 1382.0]:
		back.draw_rect(Rect2(x, 215, 16, 375), Color("#23323e"))
		back.draw_line(Vector2(x + 3, 230), Vector2(x + 3, 578), Color("#425360"), 2, true)
		back.draw_line(Vector2(x - 43, 236), Vector2(x + 16, 295), Color("#293c49"), 8, true)
	for x in [48.0, 1100.0]:
		back.draw_texture_rect(PIPE, Rect2(x, 195, 340, 170), false, Color("#7f8b9570"))
	for x in [400.0, 1040.0, 1420.0]:
		back.draw_polygon(PackedVector2Array([Vector2(x, 236), Vector2(x + 34, 236),
			Vector2(x + 128, 424), Vector2(x - 77, 424)]),
			PackedColorArray([Color("#f5ce9218"), Color("#f5ce9218"), Color("#f5ce9200"), Color("#f5ce9200")]))
		back.draw_line(Vector2(x - 4, 236), Vector2(x + 38, 236), Color("#bca57b"), 4, true)
	back.draw_rect(Rect2(850, 453, 112, 137), Color("#152632"))
	for x in [850.0, 958.0]:
		back.draw_line(Vector2(x, 453), Vector2(x, 590), DIM, 4, true)
	back.draw_line(Vector2(850, 453), Vector2(962, 453), DIM, 5, true)
	if not gaps.is_empty():
		var gap: Vector2 = gaps[0]
		for side in [-1.0, 1.0]:
			var edge: float = gap.x if side < 0 else gap.y
			var broken := PackedVector2Array([Vector2(edge + side * 150, 220), Vector2(edge + side * 42, 244),
				Vector2(edge - side * 12, 310), Vector2(edge + side * 28, 357), Vector2(edge + side * 118, 331)])
			back.draw_colored_polygon(broken, Color("#1c2c37"))
			back.draw_polyline(broken, Color("#52626e"), 3, true)
			back.draw_line(Vector2(edge + side * 34, 263), Vector2(edge + side * 73, 320), DIM, 5, true)
			back.draw_polyline(PackedVector2Array([Vector2(edge, 603), Vector2(edge + side * 18, 640),
				Vector2(edge + side * 6, 705)]), Color("#3b5260"), 3, true)
		back.draw_polygon(PackedVector2Array([rescue + Vector2(-22, -282), rescue + Vector2(22, -282),
			rescue + Vector2(100, -8), rescue + Vector2(-100, -8)]),
			PackedColorArray([Color("#e7d4ad30"), Color("#e7d4ad30"), Color("#e7d4ad00"), Color("#e7d4ad00")]))
		back.draw_line(rescue + Vector2(-25, -282), rescue + Vector2(25, -282), Color("#d6c39f"), 5, true)
	for x in [exit_x - 76.0, exit_x + 76.0]:
		back.draw_line(Vector2(x, 357), Vector2(x, 708), Color("#304754"), 6, true)
		for y in range(376, 708, 38):
			back.draw_line(Vector2(x - 6, y), Vector2(x + 6, y), DIM, 2, true)
	back.draw_line(Vector2(exit_x - 76, 357), Vector2(exit_x + 76, 357), DIM, 5, true)


static func draw(level) -> void:
	var art: Node2D = level.hazards
	var console: Vector2 = level.room["tasks"][0][0]
	var treads: Array = level.room["one_way_ledges"].duplicate()
	treads.append(Vector3(console.x - 84, console.x + 84, console.y))
	for tread: Vector3 in treads:
		for x in [tread.x + 7, tread.y - 27]:
			art.draw_line(Vector2(x, tread.z - 1), Vector2(x + 20, tread.z - 1), SAFE, 3, true)
	var miners_out: bool = level.objective > 0
	for x in [863.0, 947.0]:
		art.draw_circle(Vector2(x, 466), 4, SAFE if miners_out else DIM)
	if not level.room.get("gaps", []).is_empty():
		var gap: Vector2 = level.room["gaps"][0]
		for edge in [gap.x, gap.y]:
			art.draw_line(Vector2(edge, 588), Vector2(edge, 602), DIM, 3, true)
		var rescue: Vector2 = level.room["tasks"].back()[0]
		art.draw_line(rescue + Vector2(-28, -1), rescue + Vector2(28, -1), SAFE if miners_out else DIM, 3, true)
	var ready: bool = level.objective >= level.room["tasks"].size()
	var exit_color := SAFE if ready else DIM
	var exit_x: float = level.exit_point.x
	for x in [exit_x - 58.0, exit_x + 58.0]:
		art.draw_line(Vector2(x, 560), Vector2(x, 585), exit_color, 3, true)
	art.draw_line(Vector2(exit_x - 50, 589), Vector2(exit_x + 50, 589), exit_color, 3, true)
	art.draw_polyline(PackedVector2Array([Vector2(exit_x - 14, 389), Vector2(exit_x, 398), Vector2(exit_x + 14, 389)]), exit_color, 3, true)
	if is_instance_valid(level.door):
		var lamp: Vector2 = level.door.position - Vector2(0, 64)
		var glow := 1.0
		if level.moving_room:
			var rest_y: float = 590.0 - level.door.texture.get_height() * level.door.scale.y * .43
			var travel: float = clampf((level.door.position.y - rest_y) / 104.0, 0.0, 1.0)
			glow = .65 + .35 * sin(travel * TAU * 2)
		for side in [-1.0, 1.0]:
			art.draw_circle(lamp + Vector2(side * 40, 0), 4, Color(exit_color, glow))
