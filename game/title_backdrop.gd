extends RefCounted

const OrbitArt = preload("res://orbit_art.gd")
const SHIP := preload("res://art/SH_SWALLOW.png")


static func draw(canvas: Node2D) -> void:
	OrbitArt.deep_field(canvas, 12.0, 0.0)
	canvas.draw_rect(Rect2(0, 0, 1280, 720), Color("#08121d55"))
	var orbit := PackedVector2Array()
	for step in range(49):
		var angle := -.95 + step * TAU / 48.0
		orbit.append(Vector2(1055, 327) + Vector2(cos(angle) * 320, sin(angle) * 183).rotated(-.28))
	canvas.draw_polyline(orbit, Color("#81a8ba33"), 1.2, true)
	OrbitArt.planet(canvas, OrbitArt.X17, Vector2(1050, 306), 246, Color("#c4c6cc"))
	canvas.draw_arc(Vector2(1050, 306), 256, 3.45, 4.45, 28, Color("#aec8d52a"), 2, true)
	# The foreground berth frames the ship, leaving the route into the distance open.
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(746, 637), Vector2(882, 565),
		Vector2(1280, 575), Vector2(1280, 720), Vector2(746, 720)]), Color("#0c1823"))
	canvas.draw_line(Vector2(882, 565), Vector2(1280, 575), Color("#4f6876"), 3, true)
	var ship_size := SHIP.get_size() * (281.0 / SHIP.get_width())
	canvas.draw_texture_rect(SHIP, Rect2(Vector2(1102, 574) - ship_size, ship_size), false, Color("#b3c1c9"))
	for x in [966.0, 1080.0, 1194.0]:
		canvas.draw_line(Vector2(x, 592), Vector2(x + 24, 592), Color("#a0d7c25c"), 2, true)
	canvas.draw_rect(Rect2(1222, 448, 58, 272), Color("#101d28"))
	canvas.draw_rect(Rect2(1210, 448, 70, 12), Color("#314756"))
	canvas.draw_line(Vector2(1233, 464), Vector2(1233, 526), Color("#bd95655a"), 3, true)
	# A flat dark menu field blends into the distant art, rather than competing with it.
	var shade := Color("#081019f5")
	canvas.draw_rect(Rect2(0, 0, 610, 720), shade)
	canvas.draw_polygon(PackedVector2Array([Vector2(610, 0), Vector2(850, 0),
		Vector2(850, 720), Vector2(610, 720)]), PackedColorArray([shade, Color(shade, 0), Color(shade, 0), shade]))
