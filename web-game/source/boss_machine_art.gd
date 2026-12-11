extends RefCounted

const MODEL_WIDTH := 11.2
const CAMERA_HEIGHT := 3.6
const HULLS := {
	&"serpent": preload("res://art/bosses/serpent.png"),
	&"twins": preload("res://art/bosses/twins_chassis.png"),
	&"skull": preload("res://art/bosses/skull.png"),
	&"hydra": preload("res://art/bosses/hydra.png"),
	&"drill": preload("res://art/bosses/drill.png"),
	&"dredger": preload("res://art/bosses/dredger.png"),
	&"flagship": preload("res://art/bosses/flagship.png"),
	&"archive": preload("res://art/bosses/archive.png"),
	&"warden": preload("res://art/bosses/warden.png"),
	&"command": preload("res://art/bosses/command.png"),
}
const WIDTHS := {&"serpent": 689.0, &"twins": 671.0, &"skull": 641.0, &"hydra": 727.0,
	&"drill": 440.0, &"dredger": 477.0, &"flagship": 553.0,
	&"archive": 462.0, &"warden": 475.0, &"command": 474.0}
const ROTOR := preload("res://art/bosses/archive_rotor.png")
const TWIN_ARMS := [preload("res://art/bosses/twins_left_arm.png"), preload("res://art/bosses/twins_right_arm.png")]
const METAL := Color("#728e9c")
const DARK := Color("#253646")


static func scale_for(kind: StringName) -> float:
	return WIDTHS[kind] / MODEL_WIDTH


static func hull_rect(kind: StringName) -> Rect2:
	var image: Texture2D = HULLS[kind]
	var width: float = WIDTHS[kind]
	var extent := image.get_size() * (width / image.get_width())
	return Rect2(Vector2(-width * .5, -CAMERA_HEIGHT * scale_for(kind) - extent.y * .5), extent)


static func point(foot: Vector2, scale: float, x: float, z: float) -> Vector2:
	return foot + Vector2(x, -z) * scale


static func draw_systems(canvas: Node2D, kind: StringName, foot: Vector2, age: float,
		charge: float, firing: bool, power: bool, mirrored := false) -> void:
	var scale := scale_for(kind)
	var alpha := 1.0 if power else .27
	var spin := age if power else 0.0
	match kind:
		&"archive":
			var center := point(foot, scale, 0, 3.62)
			var radius := 1.56 * scale
			canvas.draw_set_transform(center, spin * .62 + charge * .32)
			canvas.draw_texture_rect(ROTOR, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color(1, 1, 1, alpha))
			canvas.draw_set_transform(Vector2.ZERO)
			_glow(canvas, center, Color("#d5acff"), alpha * (.42 + charge * .48), 31)
		&"dredger":
			_glow(canvas, point(foot, scale, 0, 3.39), Color("#5eefd2"), alpha * (.37 + charge * .4), 29)
			for side in [-1.0, 1.0]:
				var joint := point(foot, scale, side * 2.88, 3.35)
				_dial(canvas, joint, 15, side * spin * 2.4, Color("#7cddd0"), alpha)
		&"flagship":
			for x in [-2.75, 2.66]:
				var collar := point(foot, scale, x, 2.69)
				var mouth := collar + Vector2(2, 22 + charge * 19 - (9 if firing else 0))
				canvas.draw_line(collar, mouth, Color("#303d50"), 23, true)
				canvas.draw_line(collar, mouth, Color("#637282"), 11, true)
				canvas.draw_line(mouth - Vector2(8, 0), mouth + Vector2(8, 0), Color("#ffb26a", alpha), 4, true)
				_glow(canvas, mouth, Color("#ff9056"), alpha * charge, 20)
		&"warden":
			for x in [-1.97, 1.7]:
				var fan := point(foot, scale, x, 2.32)
				_dial(canvas, fan, 17, spin * (4 + charge * 8), Color("#9ddfff"), alpha)
				_glow(canvas, fan, Color("#75dbff"), alpha * charge, 25)
		&"command":
			var center := point(foot, scale, 0, 3.72)
			for petal in range(6):
				var angle := petal * TAU / 6 + spin * .34
				var slide := charge * 16.0 + (9.0 if firing else 0.0)
				var part := center + Vector2.from_angle(angle) * (34.0 + slide)
				canvas.draw_set_transform(part, angle)
				canvas.draw_colored_polygon(PackedVector2Array([Vector2(-9,-16), Vector2(7,-13),
					Vector2(12,-5), Vector2(11,11), Vector2(-8,16)]), Color(DARK, alpha))
				canvas.draw_line(Vector2(7,-9), Vector2(7,8), Color("#ec776c", alpha), 3, true)
			canvas.draw_set_transform(Vector2.ZERO)
			_glow(canvas, center, Color("#ff6756"), alpha * (.40 + charge * .56), 35)
			for side in [-1.0, 1.0]:
				var height := 4.43 if ((side > 0) == (floori(age / 4.5) % 2 == 1)) else 2.35
				_glow(canvas, point(foot, scale, side * 3.87, height), Color("#ff8067"), alpha * charge, 18)
		&"drill":
			var choke := point(foot, scale, 2.1 if mirrored else -2.1, 2.64)
			_dial(canvas, choke, 21, spin * (5 + charge * 12), Color("#ffc071"), alpha)


static func arm(canvas: Node2D, shoulder: Vector2, wrist: Vector2, turn: float, working: bool) -> void:
	var elbow := shoulder.lerp(wrist, .46) - Vector2(turn * 8, 56.0)
	_piston(canvas, shoulder, elbow, 27)
	_piston(canvas, elbow, wrist, 22)
	canvas.draw_circle(elbow, 18, DARK, true)
	canvas.draw_circle(elbow, 12, METAL, true)
	canvas.draw_circle(elbow, 5, Color("#d9b06f"), true)
	canvas.draw_colored_polygon(PackedVector2Array([wrist + Vector2(-29,-13), wrist + Vector2(26,-13),
		wrist + Vector2(31,2), wrist + Vector2(17,14), wrist + Vector2(-21,14), wrist + Vector2(-31,3)]),
		Color("#5c7881"))
	canvas.draw_line(wrist - Vector2(15, 7), wrist + Vector2(15, -7), Color("#a8c1bd"), 3.2, true)
	for side in [-1.0, 1.0]:
		var offset: float = side * (13 if working else 20)
		canvas.draw_polyline(PackedVector2Array([wrist + Vector2(side * 20, 8), wrist + Vector2(offset, 18),
			wrist + Vector2(offset * .72, 24)]), Color("#9fb5b8"), 7.5, true)


static func _piston(canvas: Node2D, a: Vector2, b: Vector2, width: float) -> void:
	canvas.draw_line(a, b, DARK, width, true)
	canvas.draw_line(a, a.lerp(b, .65), METAL, width - 6, true)
	canvas.draw_line(a.lerp(b, .19) - Vector2(0, 3), b - Vector2(0, 3), Color("#c5d5d1"), 3, true)


static func _dial(canvas: Node2D, p: Vector2, radius: float, angle: float, tint: Color, opacity: float) -> void:
	canvas.draw_arc(p, radius, 0, TAU, 26, Color("#21313b", opacity), 4, true)
	for spoke in range(5):
		var direction := Vector2.from_angle(angle + spoke * TAU / 5)
		canvas.draw_line(p + direction * (radius * .43), p + direction * radius,
			Color(tint, opacity * .72), 2.1, true)


static func _glow(canvas: Node2D, position: Vector2, tint: Color, amount: float, radius: float) -> void:
	canvas.draw_circle(position, radius, Color(tint, .22 * amount), true)
	canvas.draw_circle(position, radius * .63, Color(tint, .17 * amount), true)
	canvas.draw_arc(position, radius * .65, 0, TAU, 28, Color(tint, .82 * amount), 2.3, true)
