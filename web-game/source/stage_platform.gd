extends AnimatableBody2D

const Pilot = preload("res://player.gd")

const PALETTES := {
	&"cargo": Color("#ffb571"),
	&"tide": Color("#6ee5e2"),
	&"salvage": Color("#d9adff"),
	&"light": Color("#93efff"),
	&"heater": Color("#ffd386"),
	&"array": Color("#f4ab78"),
}

var kind: StringName
var launch: Vector2
var berth: Vector2
var width: float
var period: float
var required_step: int
var powered := false
var one_way_trip := false
var stalled := false
var elapsed := 0.0
var cache_released := false
var deck: CollisionShape2D


func configure(spec: Array, objective: int) -> void:
	collision_layer = Pilot.PLATFORM_LAYER
	kind = spec[0]
	launch = spec[1]
	berth = spec[2]
	width = spec[3]
	period = spec[4]
	required_step = spec[5]
	powered = objective >= required_step
	position = launch
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 14)
	deck = CollisionShape2D.new()
	deck.shape = shape
	deck.position.y = 7
	deck.one_way_collision = true
	deck.one_way_collision_margin = 5
	deck.disabled = kind == &"light"
	add_child(deck)


static func trim_fixed_deck(sprite: Sprite2D) -> void:
	var deck_height := 128.0
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0, 0, sprite.texture.get_width(), deck_height)
	sprite.offset.y -= (sprite.texture.get_height() - deck_height) * .5


func _physics_process(delta: float) -> void:
	if powered and not stalled:
		elapsed = minf(period, elapsed + delta) if one_way_trip else fposmod(elapsed + delta, period)
	var phase := elapsed / period
	if kind == &"light":
		var bridging := powered and phase >= .23 and phase < .83
		if deck.disabled == bridging:
			deck.set_deferred("disabled", not bridging)
	elif powered and launch != berth:
		var travel := smoothstep(0.0, 1.0, phase) if one_way_trip else smoothstep(.11, .44, phase) - smoothstep(.60, .94, phase)
		position = launch.lerp(berth, travel)
	queue_redraw()


func warms(foot: Vector2) -> bool:
	return kind == &"heater" and powered and absf(foot.y - position.y) < 11.0 and absf(foot.x - position.x) < width * .5


func release_cache(foot: Vector2) -> bool:
	if cache_released or not powered or deck.disabled or absf(foot.y - position.y) > 5.0:
		return false
	var offset := foot.x - position.x
	var at_drop := absf(offset) < width * .5 and position.distance_to(berth) < 3.0
	if kind == &"light":
		at_drop = offset > width * .22 and offset < width * .5
	if not at_drop:
		return false
	cache_released = true
	return true


func _draw() -> void:
	var half := width * .5
	var accent: Color = PALETTES[kind]
	if kind == &"light":
		var warming := powered and elapsed / period < .23
		for side in [-1.0, 1.0]:
			var x: float = half * side
			draw_rect(Rect2(x - 9, -15, 18, 27), Color("#354e62"))
			draw_circle(Vector2(x, -6), 4, accent if powered else accent.darkened(.66), true)
		if not deck.disabled:
			draw_rect(Rect2(-half, -4, width, 22), Color(accent, .25))
			draw_line(Vector2(-half, 0), Vector2(half, 0), accent, 5, true)
			for notch in range(1, 12):
				draw_line(Vector2(-half + notch * width / 12, 4), Vector2(-half + notch * width / 12 - 9, 12),
					Color(accent, .62), 2, true)
			if not cache_released:
				_draw_cache(Vector2(half - 18, -17))
			if elapsed / period >= .76:
				draw_dashed_line(Vector2(-half, 0), Vector2(half, 0), Color("#ffcf9d"), 3, 12, true, true)
		elif warming:
			draw_dashed_line(Vector2(-half, 0), Vector2(half, 0), Color(accent, .37 + .5 * elapsed / period), 3, 9, true, true)
		return

	var support := Vector2(0, -38) if kind in [&"cargo", &"salvage"] else Vector2(0, 34)
	var a := launch - position + support
	var b := berth - position + support
	draw_line(a, b, Color("#566b7f"), 7, true)
	draw_line(a, b, Color(accent, .44), 2, true)
	for point in [a, b]:
		draw_circle(point, 7, Color("#202f41"), true)
		draw_circle(point, 3, accent.darkened(.22), true)
	if kind in [&"cargo", &"salvage"]:
		for side in [-1.0, 1.0]:
			var cable := Vector2(half * .57 * side, 0)
			draw_line(support, cable, Color("#758593"), 2.8, true)
	else:
		draw_line(support, Vector2.ZERO, Color("#697a88"), 7, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-half, 0), Vector2(half, 0),
		Vector2(half - 11, 17), Vector2(-half + 11, 17)]), Color("#475d6f"))
	draw_line(Vector2(-half + 10, 16), Vector2(half - 10, 16), Color("#233140"), 3, true)
	draw_line(Vector2(-half, 0), Vector2(half, 0), accent.darkened(.12), 4, true)
	if kind == &"tide":
		var indicator := Vector2(0, 8)
		draw_rect(Rect2(-19, 1, 38, 15), Color("#152d3b"))
		if powered and launch != berth:
			for x in [-10, 0, 10]:
				draw_polyline(PackedVector2Array([indicator + Vector2(x - 4, 3),
					indicator + Vector2(x, -2), indicator + Vector2(x + 4, 3)]), accent, 2, true)
		else:
			draw_line(indicator + Vector2(-13, 0), indicator + Vector2(13, 0), accent, 3, true)
			draw_line(Vector2(-half + 5, -2), Vector2(half - 5, -2), accent, 2, true)
	if kind == &"heater" and powered:
		draw_rect(Rect2(-half + 5, -55, width - 10, 52), Color(accent, .13 + .04 * sin(elapsed * 10)))
	if one_way_trip:
		var fire := accent if powered else accent.darkened(.73)
		var furnace := Vector2(-half + 28, -19)
		var beacon := Vector2(half - 20, -59)
		draw_line(beacon, Vector2(beacon.x, -4), Color("#624a3b"), 5, true)
		draw_rect(Rect2(beacon - Vector2(18, 8), Vector2(36, 16)), Color("#192b36"))
		draw_rect(Rect2(beacon - Vector2(13, 4), Vector2(26, 7)), accent)
		draw_line(Vector2(-half + 4, -1), Vector2(half - 4, -1), accent, 3, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-half + 4, 4), Vector2(half - 4, 4),
			Vector2(half - 16, 21), Vector2(-half + 16, 21)]), Color("#d8c5a4"))
		draw_line(Vector2(-half + 17, 20), Vector2(half - 17, 20), Color("#604b3f"), 4, true)
		draw_circle(Vector2(-half + 27, 24), 7, Color("#94a0a1"), true)
		draw_circle(Vector2(half - 27, 24), 7, Color("#94a0a1"), true)
		draw_rect(Rect2(furnace - Vector2(18, 25), Vector2(36, 43)), Color("#ae987a"))
		draw_line(furnace + Vector2(-12, -25), furnace + Vector2(-12, -32), Color("#8d928b"), 6, true)
		draw_circle(furnace, 13, Color("#252c33"), true)
		draw_circle(furnace, 9, fire, true)
		for slat in [-4, 1, 6]:
			draw_line(furnace + Vector2(-8, slat), furnace + Vector2(8, slat), Color("#665243"), 2, true)
		if powered:
			draw_arc(furnace + Vector2(2, 11), 34 + sin(elapsed * 11.0) * 3, -PI, 0, 23, Color(fire, .26), 3, true)
		if stalled:
			draw_circle(Vector2(half - 16, -11), 6, Color("#ff806d"), true)
		var docked := powered and elapsed >= period
		var running := powered and not stalled and not docked
		var sign_at := Vector2(half - 86, -77)
		var sign_color := Color("#a4ead0") if docked else (accent if running else Color("#ffb6a1"))
		draw_rect(Rect2(sign_at - Vector2(6, 16), Vector2(88, 26)), Color("#192b36"))
		if docked:
			draw_polyline(PackedVector2Array([sign_at + Vector2(0, -4),
				sign_at + Vector2(4, 1), sign_at + Vector2(12, -9)]), sign_color, 2.5, true)
		elif running:
			draw_colored_polygon(PackedVector2Array([sign_at + Vector2(0, -10),
				sign_at + Vector2(0, 4), sign_at + Vector2(11, -3)]), sign_color)
		else:
			draw_rect(Rect2(sign_at + Vector2(0, -10), Vector2(10, 14)), sign_color)
		draw_string(ThemeDB.fallback_font, sign_at + Vector2(17, 1),
			tr("CONVOY_CART_DOCKED" if docked else ("REVIEW_CONVOY_RUNNING" if running else "REVIEW_CONVOY_STOPPED")),
			HORIZONTAL_ALIGNMENT_LEFT, 62, 12, sign_color)
	for lamp in range(3):
		var lamp_color := accent if powered else accent.darkened(.63)
		if kind == &"array" and powered and lamp != int(elapsed * 7) % 3:
			lamp_color = lamp_color.darkened(.53)
		draw_rect(Rect2(-17 + lamp * 13, 6, 9, 5), lamp_color)
	if powered and not cache_released:
		_draw_cache(Vector2(0, -17))


func _draw_cache(at: Vector2) -> void:
	var tint := Color("#8bdfff")
	draw_circle(at, 13, Color(tint, .18), true)
	draw_rect(Rect2(at - Vector2(10, 6), Vector2(20, 12)), Color("#294b66"))
	for cell in range(3):
		draw_rect(Rect2(at + Vector2(-7 + cell * 5, -3), Vector2(3, 6)), tint)
