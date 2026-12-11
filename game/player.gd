extends CharacterBody2D

signal footfall(running: bool)
signal jumped
signal landed(impact: float)

const WALK_SPEED := 300.0
const RUN_SPEED := 395.0
const CRAWL_SPEED := 105.0
const GRAVITY := 855.0
const JUMP_SPEED := -630.0
const LOW_GRAVITY := .58
const PLATFORM_LAYER := 2
const TERRAIN_MASK := 1 | PLATFORM_LAYER
const CELL := Vector2i(256, 320)
const SHEET := preload("res://art/CHR_LIN_motion.png")

var body_shape: CollisionShape2D
var upright_shape: CapsuleShape2D
var prone_shape: CapsuleShape2D
var prone := false
var drop_time := 0.0
var portrait := AnimatedSprite2D.new()
var locked := false
var grace := 0.0
var jump_buffer := 0.0
var takeoff := 0.0
var landing := 0.0
var speed_scale := 1.0
var aim_locked := false
var low_gravity_chambers: Array = []
var sealed_gear := false
var thermal_gear := false
var buffer_installed := false
var buffer_charged := false

static func configure_input() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_bind("move_right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_bind("sprint", [KEY_SHIFT], [JOY_BUTTON_LEFT_SHOULDER])
	_bind("skip_departure", [KEY_ESCAPE], [JOY_BUTTON_START])
	_bind("fire", [KEY_J], [JOY_BUTTON_RIGHT_SHOULDER])
	_bind("aim_up", [KEY_I], [], JOY_AXIS_RIGHT_Y, -1.0)
	_bind("aim_down", [KEY_K], [], JOY_AXIS_RIGHT_Y, 1.0)
	_bind("aim_lock", [KEY_L], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_bind("aim_left", [], [], JOY_AXIS_RIGHT_X, -1.0)
	_bind("aim_right", [], [], JOY_AXIS_RIGHT_X, 1.0)
	_bind("prone", [KEY_S, KEY_DOWN], [JOY_BUTTON_B])
	_bind("jump", [KEY_SPACE, KEY_W, KEY_UP], [JOY_BUTTON_A])
	_bind("interact", [KEY_E], [JOY_BUTTON_X])
	_bind("restore_checkpoint", [KEY_R], [JOY_BUTTON_Y])

static func _bind(action: StringName, keys: Array, buttons: Array, axis := -1, direction := 0.0) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.23)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)
	for button in buttons:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		InputMap.action_add_event(action, event)
	if axis >= 0:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = direction
		InputMap.action_add_event(action, event)

func _ready() -> void:
	var clips := SpriteFrames.new()
	clips.remove_animation("default")
	_add_clip(clips, &"walk", 0, 8, 12.0, true)
	_add_clip(clips, &"run", 8, 8, 16.0, true)
	_add_clip(clips, &"takeoff", 16, 2, 20.0)
	_add_clip(clips, &"rise", 18, 2, 10.0)
	_add_clip(clips, &"fall", 20, 2, 10.0)
	_add_clip(clips, &"land", 22, 2, 16.0)
	_add_clip(clips, &"idle", 24, 4, 5.0, true)
	_add_clip(clips, &"prone_down", 28, 2, 14.0)
	_add_clip(clips, &"prone", 30, 2, 7.0, true)
	portrait.sprite_frames = clips
	portrait.offset = Vector2(0, -136.13)
	portrait.scale = Vector2.ONE * (53.0 / 101.587)
	add_child(portrait)
	portrait.play(&"idle")
	portrait.frame_changed.connect(_on_stride_frame)

func _add_clip(clips: SpriteFrames, clip: StringName, first: int, count: int, fps: float, loop := false) -> void:
	clips.add_animation(clip)
	clips.set_animation_speed(clip, fps)
	clips.set_animation_loop(clip, loop)
	for index in range(first, first + count):
		var tile := AtlasTexture.new()
		tile.atlas = SHEET
		tile.region = Rect2(Vector2i(index % 8, floori(index / 8.0)) * CELL, CELL)
		tile.filter_clip = true
		clips.add_frame(clip, tile)

func _physics_process(delta: float) -> void:
	if locked:
		aim_locked = false
		portrait.speed_scale = 1.0
		_set_prone(false)
		_set_pose(&"idle")
		return

	var axis := Input.get_axis("move_left", "move_right")
	var running := Input.is_action_pressed("sprint")
	var grounded := is_on_floor()
	var low_g := in_low_gravity()
	var gravity_factor := LOW_GRAVITY if low_g else 1.0
	var jump_pressed := Input.is_action_just_pressed("jump")
	var wants_prone := grounded and Input.is_action_pressed("prone") and not jump_pressed
	if wants_prone:
		_set_prone(true)
	elif prone and _standing_clear():
		_set_prone(false)
	drop_time = maxf(0.0, drop_time - delta)
	var speed := CRAWL_SPEED if prone else (RUN_SPEED if running else WALK_SPEED)
	velocity.x = move_toward(velocity.x, axis * speed * speed_scale, delta * (2600.0 if grounded else 2100.0))
	grace = (.128 if low_g else .095) if grounded else maxf(0.0, grace - delta)
	jump_buffer = 0.12 if jump_pressed else maxf(0.0, jump_buffer - delta)
	if jump_buffer > 0.0 and grace > 0.0 and not prone:
		velocity.y = JUMP_SPEED * sqrt(gravity_factor)
		grace = 0.0
		jump_buffer = 0.0
		takeoff = 0.10
		landing = 0.0
		jumped.emit()
	elif not grounded:
		velocity.y += GRAVITY * gravity_factor * delta
	if Input.is_action_just_released("jump") and velocity.y < -250.0:
		velocity.y = -250.0
	var impact := velocity.y
	move_and_slide()
	update_aim_facing(axis)
	if not grounded and is_on_floor() and impact > 235.0:
		landing = 0.13
		landed.emit(impact)
	_update_pose()
	var running_pose := portrait.animation in [&"walk", &"run"]
	portrait.speed_scale = -1.0 if aim_locked and running_pose and (velocity.x < 0.0) != portrait.flip_h else 1.0
	takeoff = maxf(0.0, takeoff - delta)
	landing = maxf(0.0, landing - delta)
	queue_redraw()


func update_aim_facing(axis: float) -> void:
	aim_locked = Input.is_action_pressed("aim_lock")
	var stick_aim := Input.get_axis("aim_left", "aim_right")
	if aim_locked:
		if absf(stick_aim) >= .28:
			portrait.flip_h = stick_aim < 0.0
	elif absf(axis) > 0.15:
		portrait.flip_h = axis < 0.0


func in_low_gravity() -> bool:
	for chamber: Vector2 in low_gravity_chambers:
		if position.x >= chamber.x and position.x <= chamber.y:
			return true
	return false


func _draw() -> void:
	var side := -1.0 if portrait.flip_h else 1.0
	var down := portrait.animation in [&"prone_down", &"prone"]
	if in_low_gravity() and is_on_floor():
		for x in [-13.0, 10.0]:
			draw_line(Vector2(x - 6, -.5), Vector2(x + 6, -.5), Color("#a6ecff"), 3, true)
		draw_arc(Vector2(0, 1), 22, .08, PI - .08, 18, Color("#9ce7fa88"), 2, true)
	if sealed_gear or thermal_gear:
		var mount := Vector2(-25 * side, -62) if not down else Vector2(-11 * side, -27)
		var trim := Color("#ffcb88") if thermal_gear else Color("#8ae2d4")
		draw_rect(Rect2(mount - Vector2(7, 14), Vector2(14, 28)), Color("#374b59"))
		for rib in [-7, 0, 7]:
			draw_line(mount + Vector2(-5, rib), mount + Vector2(5, rib), trim, 2, true)
	if buffer_installed:
		var socket := Vector2(-23 * side, -79) if not down else Vector2(-18 * side, -31)
		var light := Color("#aeefff") if buffer_charged else Color("#50616d")
		draw_colored_polygon(PackedVector2Array([socket + Vector2(-7, -7), socket + Vector2(7, -7),
			socket + Vector2(9, 1), socket + Vector2(0, 10), socket + Vector2(-9, 1)]), Color("#263d51"))
		draw_line(socket + Vector2(-3, -2), socket + Vector2(3, -2), light, 3, true)

func _on_stride_frame() -> void:
	if locked or not is_on_floor() or absf(velocity.x) < 28.0 or portrait.frame not in [0, 4]:
		return
	if portrait.animation in [&"walk", &"run"]:
		footfall.emit(portrait.animation == &"run")


func configure_hitbox() -> void:
	collision_mask |= PLATFORM_LAYER
	upright_shape = CapsuleShape2D.new()
	upright_shape.radius = 16.0
	upright_shape.height = 104.0
	prone_shape = CapsuleShape2D.new()
	prone_shape.radius = 16.0
	prone_shape.height = 34.0
	body_shape = CollisionShape2D.new()
	body_shape.shape = upright_shape
	body_shape.position.y = -52.0
	add_child(body_shape)

func _set_prone(next: bool) -> void:
	if next == prone:
		return
	prone = next
	drop_time = 0.145 if next else 0.0
	body_shape.shape = prone_shape if prone else upright_shape
	body_shape.position.y = -17.0 if prone else -52.0

func _standing_clear() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = upright_shape
	query.transform = Transform2D(0.0, global_position - Vector2(0, 53.5))
	query.exclude = [get_rid()]
	query.collision_mask = collision_mask & ~PLATFORM_LAYER
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()

func hurt_box() -> Rect2:
	if prone:
		return Rect2(position - Vector2(42, 34), Vector2(84, 34))
	return Rect2(position - Vector2(19, 101), Vector2(38, 97))

func _update_pose() -> void:
	if prone and is_on_floor():
		_set_pose(&"prone_down" if drop_time > 0.0 else &"prone")
	elif not is_on_floor():
		if takeoff > 0.0:
			_set_pose(&"takeoff")
		else:
			_set_pose(&"rise" if velocity.y < 0.0 else &"fall")
	elif landing > 0.0:
		_set_pose(&"land")
	elif absf(velocity.x) > WALK_SPEED + 25.0:
		_set_pose(&"run")
	elif absf(velocity.x) > 12.0:
		_set_pose(&"walk")
	else:
		_set_pose(&"idle")

func _set_pose(clip: StringName) -> void:
	if portrait.animation != clip:
		portrait.play(clip)

func respawn(at: Vector2) -> void:
	_set_prone(false)
	position = at
	velocity = Vector2.ZERO
	grace = 0.0
	jump_buffer = 0.0
	takeoff = 0.0
	landing = 0.0
	aim_locked = false
	portrait.speed_scale = 1.0
	_set_pose(&"idle")
