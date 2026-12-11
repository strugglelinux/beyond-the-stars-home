extends CanvasLayer

signal return_requested
signal entry_requested

const Pilot = preload("res://player.gd")
const OrbitArt = preload("res://orbit_art.gd")
const SHIP := preload("res://art/SH_SWALLOW.png")
const DOOR := preload("res://art/ENV_DOOR.png")
const CONSOLE := preload("res://art/ENV_CONSOLE.png")
const CRATE := preload("res://art/ENV_CRATE.png")
const FLOOR := 518.0
const TERMINAL_X := 1021.0
const SIZE := Vector2(1280, 720)
const INK := Color("#101a29ed")
const LIGHT := Color("#e3eaf2")
const ACCENT := Color("#a5e7dc")

var world: Node2D
var pilot: Pilot
var prompt: Label
var status: Label
var timer := 0.0
var terminal_read := false


func _ready() -> void:
	var container := SubViewportContainer.new()
	container.size = SIZE
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.stretch = true
	add_child(container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE)
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	world = Node2D.new()
	viewport.add_child(world)
	world.draw.connect(_landscape)
	_solid(Rect2(0, FLOOR, 1280, 55))
	_solid(Rect2(25, 0, 25, FLOOR))
	_solid(Rect2(1123, 0, 40, FLOOR))
	_solid(Rect2(658, 368, 96, 16))
	_solid(Rect2(682, 326, 50, 42))
	_prop(SHIP, Vector2(318, 513), Vector2(269.75, 206.25), .94)
	_prop(CRATE, Vector2(704, 368), Vector2(128, 234.24), .235)
	_prop(DOOR, Vector2(1142, FLOOR), Vector2(128, 292.8), 1.12)
	_prop(CONSOLE, Vector2(TERMINAL_X, FLOOR), Vector2(128, 234.24), .41)
	pilot = Pilot.new()
	pilot.floor_snap_length = 6.0
	pilot.position = Vector2(505, FLOOR)
	world.add_child(pilot)
	pilot.configure_hitbox()
	_build_interface()


func _process(delta: float) -> void:
	timer += delta
	world.queue_redraw()
	prompt.visible = absf(pilot.position.x - TERMINAL_X) < 76.0
	if prompt.visible and Input.is_action_just_pressed("interact"):
		if terminal_read:
			entry_requested.emit()
		else:
			terminal_read = true
			status.text = "FOUNDRY_TERMINAL_READ"
			prompt.text = "FOUNDRY_TERMINAL_ENTER"


func _landscape() -> void:
	OrbitArt.foundry_surface(world, timer)
	OrbitArt.station(world)
	world.draw_line(Vector2(119, FLOOR - 2), Vector2(521, FLOOR - 2), Color("#dc9962"), 3.0, true)
	world.draw_rect(Rect2(72, FLOOR + 36, 480, 8), Color("#405269"))
	world.draw_rect(Rect2(862, FLOOR + 36, 420, 8), Color("#435e6b"))


func _solid(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.position = rect.get_center()
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collision.shape = shape
	body.add_child(collision)
	world.add_child(body)


func _prop(texture: Texture2D, at: Vector2, pivot: Vector2, scale_factor: float) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = at
	sprite.offset = texture.get_size() * .5 - pivot
	sprite.scale = Vector2.ONE * scale_factor
	world.add_child(sprite)


func _panel(rect: Rect2) -> ColorRect:
	var panel := ColorRect.new()
	panel.color = INK
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	return panel


func _label(parent: Node, key: String, at: Vector2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.text = key
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _build_interface() -> void:
	var title := _panel(Rect2(31, 25, 565, 112))
	_label(title, "FOUNDRY_CHAPTER", Vector2(18, 10), 16, ACCENT)
	_label(title, "FOUNDRY_LEVEL", Vector2(18, 36), 29, LIGHT)
	_label(title, "FOUNDRY_LANDED", Vector2(18, 77), 16, LIGHT)
	var footer := _panel(Rect2(31, 609, 1218, 83))
	status = _label(footer, "FOUNDRY_OBJECTIVE", Vector2(18, 12), 17, ACCENT)
	_label(footer, "FOUNDRY_CONTROLS", Vector2(18, 48), 14, LIGHT)
	prompt = _label(self, "FOUNDRY_TERMINAL", Vector2(925, 544), 17, LIGHT)
	prompt.visible = false
	var back := Button.new()
	back.text = "RETURN_CHECKPOINT"
	back.position = Vector2(997, 27)
	back.size = Vector2(251, 40)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(return_requested.emit)
	add_child(back)
