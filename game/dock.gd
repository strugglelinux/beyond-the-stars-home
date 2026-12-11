extends Node2D

const Pilot = preload("res://player.gd")
const LanguageSettings = preload("res://language.gd")
const DEPARTURE_SCENE := preload("res://dock_departure.tscn")
const JourneyProgress = preload("res://journey_progress.gd")
const ARRIVAL_SCENE := preload("res://foundry_arrival.tscn")
const Combat = preload("res://dock_combat.gd")
const DockAudio = preload("res://dock_audio.gd")
const Scenery = preload("res://chapter_scenery.gd")
const StagePlatform = preload("res://stage_platform.gd")
const PulseBench = preload("res://pulse_bench.gd")
const WORLD_WIDTH := 9250
const MAX_HEALTH := 7
const EDGE_WALL_WIDTH := 40
const FLOOR := 590
const SAVE_PATH := "user://dock9.json"
const SPAWNS := [Vector2(145, 590), Vector2(1265, 590), Vector2(2420, 590),
	Vector2(3610, 590), Vector2(5290, 590), Vector2(6650, 590), Vector2(8370, 590)]
const TARGETS := [Vector2(899, 482), Vector2(1815, 590), Vector2(2085, 590), Vector2(3390, 590),
	Vector2(5070, 590), Vector2(6440, 590), Vector2(7900, 590), Vector2(8870, 590)]
const PROMPTS := ["PROMPT_A", "PROMPT_B", "PROMPT_GATE", "BAY_RELEASE", "BAY_RELEASE",
	"BAY_RELEASE", "", "PROMPT_BOARD"]
const GOALS := ["GOAL_A", "GOAL_B", "GOAL_GATE", "BAY_FREIGHT", "BAY_FURNACE",
	"BAY_SECURITY", "BOSS_GOAL", "GOAL_BOARD"]
const MARKERS := ["MARKER_A", "MARKER_B", "MARKER_GATE", "FREIGHT_PANEL", "FURNACE_PANEL",
	"SECURITY_PANEL", "", "MARKER_BOARD"]
const BULKHEADS := [Vector2i(3525, 4), Vector2i(5210, 5), Vector2i(6580, 6), Vector2i(8240, 7)]
const BENCHES := [Vector2(3665, 590), Vector2(6845, 590)]
const SERVICE_RELAYS := {3: Vector2(2800, 480), 4: Vector2(4805, 390), 5: Vector2(6265, 396)}
const RELAY_LABELS := {3: "FREIGHT_RELAY", 4: "FURNACE_RELAY", 5: "SECURITY_RELAY"}
const RELAY_NOTICES := {3: "ALI_CRANE", 4: "ALI_COOLANT", 5: "ALI_EVACUATED"}
const ART := {
	"WP_PULSE": [preload("res://art/WP_PULSE.png"), Vector2(91.81, 223.15), 233.495],
	"CHR_BEACON": [preload("res://art/CHR_BEACON.png"), Vector2(128, 296.13), 101.587],
	"ENV_PLATFORM": [preload("res://art/ENV_PLATFORM.png"), Vector2(256, 87.07), 106.24],
	"ENV_DOOR": [preload("res://art/ENV_DOOR.png"), Vector2(128, 292.8), 102.154],
	"ENV_SAVE": [preload("res://art/ENV_SAVE.png"), Vector2(128, 292.8), 129.246],
	"ENV_CONSOLE": [preload("res://art/ENV_CONSOLE.png"), Vector2(128, 234.24), 212.48],
	"ENV_CRATE": [preload("res://art/ENV_CRATE.png"), Vector2(128, 234.24), 212.48],
	"ENV_PIPE": [preload("res://art/ENV_PIPE.png"), Vector2(256, 237.23), 132.8],
	"ENV_ROCK": [preload("res://art/ENV_ROCK.png"), Vector2(127.34, 190.31), 124.623],
	"SH_SWALLOW": [preload("res://art/SH_SWALLOW.png"), Vector2(269.75, 206.25), 70.975],
}

const AMBER := Color("#f6bc76")
const MINT := Color("#89edd9")
const INK := Color("#101821")
const PAPER := Color("#eaeeee")

var player: Pilot
var combat: Combat
var sound: DockAudio
var health := MAX_HEALTH
var hit_protection := 0.0
var pit_alerted := false
var weapon := 0
var scrap := 0
var saved_weapon := 0
var saved_scrap := 0
var pulse_pickup: Sprite2D
var pickup_label: Label
var health_label: Label
var boss_meter: ProgressBar
var boss_label: Label
var main_menu: Button
var bulkheads: Array[StaticBody2D] = []
var pending_boss_victory := false
var relay_online := false
var relay_hold := 0.0
var relay_lights: Dictionary = {}
var camera: Camera2D
var cargo_rail: StagePlatform
var pulse_bench: PulseBench
var gate: StaticBody2D
var shutter: Sprite2D
var gate_collision: CollisionShape2D
var markers: Array[Label] = []
var checkpoint_labels: Array[Label] = []
var language_picker: OptionButton
var stage := 0
var checkpoint := 0
var checkpoint_stage := 0
var finished := false
var hint: Label
var goal: Label
var status: Label
var step_count: Label
var arrival: CanvasLayer
var departure: CanvasLayer
var notice := ""
var notice_args: Array = []
var notice_timer := 0.0
var checkpoint_on_disk := false
var gate_motion: Tween
var hold_time := 0.0
@onready var level_select := get_node("/root/LevelSelect")

func _ready() -> void:
	Pilot.configure_input()
	_build_level()
	combat = Combat.new()
	combat.z_index = 2
	combat.pilot = player
	combat.damaged.connect(_damage)
	combat.salvaged.connect(func() -> void: scrap += 1)
	combat.repaired.connect(func() -> void:
		health = mini(MAX_HEALTH, health + 2)
		_announce("SUPPLY_REPAIR_NOTICE"))
	combat.boss_defeated.connect(func() -> void: pending_boss_victory = true)
	add_child(combat)
	sound = DockAudio.new()
	add_child(sound)
	_connect_player_audio(player)
	combat.pulse_fired.connect(sound.play_pulse)
	combat.laser_fired.connect(sound.play_laser)
	combat.cannon_fired.connect(sound.play_cannon)
	combat.exploded.connect(sound.play_explosion)
	combat.drill_sound.connect(sound.play_drill_attack)
	_build_hud()
	pulse_bench = PulseBench.new()
	add_child(pulse_bench)
	pulse_bench.purchased.connect(_buy_pulse_upgrade)
	_load_checkpoint()
	_restore("NOTICE_ENTER" if checkpoint == 0 else "NOTICE_LOAD")
	if level_select.start_at_landing:
		level_select.start_at_landing = false
		finished = true
		player.locked = true
		_show_completion()

func _build_level() -> void:
	for segment in [Vector3(0, 450, FLOOR), Vector3(575, 1510, FLOOR), Vector3(1650, WORLD_WIDTH, FLOOR), Vector3(750, 978, 482), Vector3(2420, 2580, 484), Vector3(2710, 2880, 480), Vector3(3950, 4090, 494), Vector3(4510, 4660, 476), Vector3(5435, 5615, 495), Vector3(6040, 6175, 493)]:
		_platform(segment.x, segment.y, segment.z)
	for segment in [Vector3(2915, 3180, 462), Vector3(3208, 3360, 425), Vector3(4180, 4380, 450),
		Vector3(4670, 4935, 390), Vector3(5660, 5850, 462), Vector3(6200, 6450, 396)]:
		_platform(segment.x, segment.y, segment.z)
	cargo_rail = StagePlatform.new()
	cargo_rail.configure([&"cargo", Vector2(2596, 463), Vector2(2692, 456), 84.0, 4.5, 3], stage)
	add_child(cargo_rail)
	_solid(Rect2(0, 0, EDGE_WALL_WIDTH, FLOOR), self)
	_solid(Rect2(WORLD_WIDTH - EDGE_WALL_WIDTH, 0, EDGE_WALL_WIDTH, FLOOR), self)

	_sprite("ENV_PIPE", Vector2(297, 555), 50.0).modulate = Color("#79939c")
	_sprite("ENV_PIPE", Vector2(1170, 562), 48.0).modulate = Color("#79939c")
	_sprite("ENV_PIPE", Vector2(1710, 488), 60.0).modulate = Color("#698590")
	_sprite("ENV_ROCK", Vector2(407, 590), 30.0)
	_sprite("ENV_CRATE", Vector2(700, 590), 53.0)
	_solid(Rect2(674, 537, 52, 53), self, true)
	_sprite("ENV_CRATE", Vector2(1090, 590), 40.0)
	_sprite("ENV_CRATE", Vector2(2560, 590), 60.0)
	_sprite("ENV_CRATE", Vector2(3060, 590), 50.0)
	for index in range(1, SPAWNS.size()):
		_sprite("ENV_SAVE", SPAWNS[index], 56.0)
	pulse_pickup = _sprite("WP_PULSE", Vector2(332, 541), 135.0)
	_sprite("ENV_CRATE", Vector2(327, 590), 50.0)
	pickup_label = _label(self, Vector2(240, 490), Vector2(186, 28), "PULSE_PICKUP", 16, AMBER)
	pickup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_text_style(pickup_label)
	for room in SERVICE_RELAYS:
		var relay: Vector2 = SERVICE_RELAYS[room]
		relay_lights[room] = _sprite("ENV_CONSOLE", relay, 68.0)
		_world_text_style(_label(self, relay - Vector2(65, 108), Vector2(160, 23), RELAY_LABELS[room], 15, AMBER))
	for bench in BENCHES:
		_sprite("ENV_CONSOLE", bench, 83.0).modulate = MINT
		_world_text_style(_label(self, bench - Vector2(61, 114), Vector2(125, 23), "UPGRADE_BENCH", 15, MINT))
	for x in [2580, 2970, 3680, 4070, 4550, 5400, 5740, 6200, 6700, 6950, 8410, 9110]:
		_sprite("ENV_PIPE", Vector2(x, 422), 68.0).modulate = Color("#70848d")
	_sprite("SH_SWALLOW", Vector2(8845, 554), 103.0)
	_sprite("CHR_BEACON", Vector2(9065, 590), 42.0)

	for index in range(TARGETS.size()):
		var point: Vector2 = TARGETS[index]
		if index < 6:
			_sprite("ENV_CONSOLE", point, 83.0)
		var marker := _label(self, Vector2(point.x - 72, point.y - (126 if index < 6 else 103)), Vector2(144, 30), MARKERS[index], 16, AMBER)
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_world_text_style(marker)
		markers.append(marker)
	for index in range(1, SPAWNS.size()):
		var beacon := _label(self, SPAWNS[index] + Vector2(-68, -148), Vector2(136, 26), tr("CHECKPOINT") % index, 15, MINT)
		beacon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_world_text_style(beacon)
		checkpoint_labels.append(beacon)

	gate = StaticBody2D.new()
	add_child(gate)
	gate.position = Vector2(2230, FLOOR)
	gate_collision = _solid(Rect2(-26, -550, 52, 550), gate)
	shutter = _sprite("ENV_DOOR", Vector2.ZERO, 119.0, gate)

	for spec in BULKHEADS:
		var door := StaticBody2D.new()
		add_child(door)
		door.position = Vector2(spec.x, FLOOR)
		_solid(Rect2(-24, -550, 48, 550), door)
		_sprite("ENV_DOOR", Vector2.ZERO, 114.0, door)
		bulkheads.append(door)

	player = Pilot.new()
	player.z_index = 2
	add_child(player)
	player.floor_snap_length = 6.0
	player.configure_hitbox()
	camera = Camera2D.new()
	add_child(camera)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.limit_left = 0
	camera.limit_right = WORLD_WIDTH
	camera.limit_top = 0
	camera.limit_bottom = 720

func _platform(left: float, right: float, top: float) -> void:
	var raised := top < FLOOR
	_solid(Rect2(left, top, right - left, 32), self, raised)
	var tiles := ceili((right - left) / 262.0)
	var width := (right - left) / tiles
	for index in range(tiles):
		var tile := _sprite("ENV_PLATFORM", Vector2(left + (index + 0.5) * width, top), 70.0)
		tile.scale.x = width / (4.0 * 106.24)
		if raised:
			StagePlatform.trim_fixed_deck(tile)

func _solid(rect: Rect2, parent: Node2D, one_way := false) -> CollisionShape2D:
	var body: StaticBody2D
	if parent is StaticBody2D:
		body = parent
	else:
		body = StaticBody2D.new()
		parent.add_child(body)
	if one_way:
		body.collision_layer = Pilot.PLATFORM_LAYER
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = rect.get_center()
	collision.one_way_collision = one_way
	body.add_child(collision)
	return collision

func _sprite(id: String, at: Vector2, pixels_per_meter: float, parent: Node2D = null) -> Sprite2D:
	var config: Array = ART[id]
	var sprite := Sprite2D.new()
	sprite.texture = config[0]
	sprite.offset = sprite.texture.get_size() * 0.5 - config[1]
	sprite.scale = Vector2.ONE * (pixels_per_meter / float(config[2]))
	sprite.position = at
	(self if parent == null else parent).add_child(sprite)
	return sprite

func _physics_process(delta: float) -> void:
	camera.position = Vector2(player.position.x, 360)
	if finished:
		return
	if player.position.y > FLOOR + 40.0 and not pit_alerted:
		pit_alerted = true
		sound.play_trap(&"pit")
	if player.position.y > 760.0:
		_restore("NOTICE_FELL")
		return
	hit_protection = maxf(0.0, hit_protection - delta)
	player.modulate.a = 0.46 if hit_protection > 0.0 and int(combat.age * 17.0) % 2 == 0 else 1.0
	if weapon == 0 and absf(player.position.x - 332.0) < 74.0:
		weapon = 1
		pulse_pickup.hide()
		pickup_label.hide()
		_announce("WEAPON_FOUND")
	if player.is_on_floor() and cargo_rail.release_cache(player.position):
		combat.drop_supply(player.position - Vector2(0, 24), Combat.Supply.CHARGE)
	combat.can_repair = health < MAX_HEALTH
	combat.tick(delta, stage, weapon)
	sound.start_music()
	camera.offset = Vector2(sin(combat.age * 87.0), cos(combat.age * 70.0)) * combat.shake
	if health <= 0:
		_restore("NOTICE_DOWN")
		return
	if pending_boss_victory:
		pending_boss_victory = false
		_advance()
	if stage == 7:
		if Input.is_action_just_pressed("interact"):
			_advance()
		return
	if checkpoint < 2 and stage == 3 and _near(SPAWNS[2], 42.0):
		_activate_checkpoint(2)
	elif checkpoint == 0 and stage == 1 and _near(SPAWNS[1], 42.0):
		_activate_checkpoint(1)
	var at_bench := false
	for bench in BENCHES:
		at_bench = at_bench or _near(bench, 65.0)
	if at_bench and Input.is_action_just_pressed("interact") and weapon in [1, 2]:
		pulse_bench.start(weapon, scrap, _upgrade_cost())
		return
	if _near_service_relay() and not relay_online and Input.is_action_pressed("interact"):
		relay_hold += delta
		if relay_hold >= 0.9:
			relay_online = true
			relay_lights[stage].modulate = MINT
			combat.restore_overhead_services()
			combat.burst(player.position - Vector2(0, 58), MINT, 24, 190.0)
			_announce(RELAY_NOTICES[stage])
	else:
		relay_hold = 0.0
	if stage == 2 and _ready_for_target():
		_advance()
		return
	if _ready_for_target() and _near(TARGETS[stage], 86.0) and Input.is_action_pressed("interact"):
		hold_time += delta
		if hold_time >= (0.55 if stage < 2 else 0.22):
			_advance()
	else:
		hold_time = 0.0

func _ready_for_target() -> bool:
	return stage < TARGETS.size() and stage != 6 and weapon > 0 and combat.enemies.is_empty() and (not SERVICE_RELAYS.has(stage) or relay_online)

func _near_service_relay() -> bool:
	return SERVICE_RELAYS.has(stage) and _near(SERVICE_RELAYS[stage], 72.0)

func _upgrade_cost() -> int:
	return 3 if weapon == 1 else 5


func _buy_pulse_upgrade(_specialized: bool) -> void:
	scrap -= _upgrade_cost()
	weapon += 1
	combat.weapon = weapon
	combat.burst(player.position - Vector2(0, 50), MINT, 34, 245.0)
	_announce("WEAPON_UPGRADED", [weapon])
	_store_checkpoint()

func _damage(amount: int, trap: StringName) -> void:
	if hit_protection <= 0.0 and health > 0:
		health = maxi(0, health - amount)
		hit_protection = 1.02
		if trap != &"":
			sound.play_trap(trap)
		combat.shake = maxf(combat.shake, 7.0)
		combat.burst(player.position - Vector2(0, 55), Combat.ORANGE, 13, 155.0)

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("skip_departure", false) or not event is InputEventKey:
		return
	var window := get_window()
	if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
		get_viewport().set_input_as_handled()
		window.mode = Window.MODE_WINDOWED

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restore_checkpoint", false):
		_restore("NOTICE_RESTORE")
		get_viewport().set_input_as_handled()

func _near(point: Vector2, distance: float) -> bool:
	return absf(player.position.x - point.x) <= distance and absf(player.position.y - point.y) <= 33.0

func _advance() -> void:
	if stage == 6 and level_select.complete_boss_practice():
		return
	combat.recover_parts()
	stage += 1
	hold_time = 0.0
	relay_online = false
	relay_hold = 0.0
	match stage:
		1: _announce("NOTICE_A")
		2: _announce("NOTICE_B")
		3:
			_set_gate(true, true)
			_announce("ALI_LOCKDOWN")
		4:
			_activate_checkpoint(stage - 1)
			_announce("ALI_TRAPPED")
		5, 6:
			_activate_checkpoint(stage - 1)
		7:
			_activate_checkpoint(6)
			_announce("BOSS_CLEARED")
		8:
			finished = true
			player.locked = true
			player.velocity = Vector2.ZERO
			camera.offset = Vector2.ZERO
			_play_departure()
	combat.load_wave(stage)
	_set_bulkheads()
	_update_stage()

func _set_bulkheads() -> void:
	for index in range(bulkheads.size()):
		var door: StaticBody2D = bulkheads[index]
		var open: bool = stage >= BULKHEADS[index].y
		door.get_child(0).set_deferred("disabled", open)
		door.get_child(1).visible = not open

func _play_departure() -> void:
	departure = DEPARTURE_SCENE.instantiate()
	departure.completed.connect(_show_completion, CONNECT_ONE_SHOT)
	add_child(departure)

func _show_completion() -> void:
	sound.start_music()
	departure = null
	arrival = ARRIVAL_SCENE.instantiate()
	arrival.entry_requested.connect(_enter_energy_station, CONNECT_ONE_SHOT)
	arrival.return_requested.connect(func() -> void: _restore("NOTICE_RESTORE"))
	add_child(arrival)
	_connect_player_audio(arrival.pilot)

func _enter_energy_station() -> void:
	JourneyProgress.begin(weapon, scrap)
	get_tree().change_scene_to_file(JourneyProgress.SCENE)

func _connect_player_audio(pilot: Pilot) -> void:
	pilot.footfall.connect(sound.play_step)
	pilot.jumped.connect(sound.play_takeoff)
	pilot.landed.connect(sound.play_landing)

func _set_gate(open: bool, animated := false) -> void:
	if gate_motion and gate_motion.is_running():
		gate_motion.kill()
	gate_collision.set_deferred("disabled", open)
	var target_y := -345.0 if open else 0.0
	if animated:
		gate_motion = create_tween()
		gate_motion.tween_property(shutter, "position:y", target_y, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	else:
		shutter.position.y = target_y

func _activate_checkpoint(index: int) -> void:
	checkpoint = index
	checkpoint_stage = stage
	health = MAX_HEALTH
	_store_checkpoint()
	_announce("NOTICE_SAVED" if checkpoint_on_disk else "NOTICE_SESSION", [index])

func _store_checkpoint() -> void:
	saved_weapon = weapon
	saved_scrap = scrap
	var record := {"checkpoint": checkpoint, "stage": checkpoint_stage,
		"weapon": saved_weapon, "scrap": saved_scrap}
	checkpoint_on_disk = false
	if level_select.active:
		level_select.dock_record = record
		return
	var pending := SAVE_PATH + ".tmp"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(record))
		file.close()
		checkpoint_on_disk = DirAccess.rename_absolute(pending, SAVE_PATH) == OK

func _load_checkpoint() -> void:
	if level_select.active:
		var test: Dictionary = level_select.dock_record
		checkpoint = test.get("checkpoint", 0)
		checkpoint_stage = test.get("stage", 0)
		saved_weapon = test.get("weapon", 0)
		saved_scrap = test.get("scrap", 0)
		return
	var record := read_checkpoint()
	if record.is_empty():
		return
	checkpoint = int(record["checkpoint"])
	checkpoint_stage = int(record["stage"])
	checkpoint_on_disk = true
	saved_weapon = clampi(int(record.get("weapon", 1)), 1, 3)
	saved_scrap = maxi(0, int(record.get("scrap", 0)))

static func read_checkpoint() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(SAVE_PATH)) != OK or not json.data is Dictionary:
		return {}
	var record: Dictionary = json.data
	var index: Variant = record.get("checkpoint")
	var stage: Variant = record.get("stage")
	if not index is float or not stage is float:
		return {}
	if (index == 1 and stage in [1.0, 2.0]) or (index == int(index) and index >= 2 and index < SPAWNS.size() and stage == index + 1.0):
		return record
	return {}

func _restore(message: String) -> void:
	if is_instance_valid(arrival):
		arrival.hide()
		arrival.queue_free()
		arrival = null
	if is_instance_valid(departure):
		departure.hide()
		departure.queue_free()
		departure = null
	stage = checkpoint_stage
	weapon = saved_weapon
	scrap = saved_scrap
	health = MAX_HEALTH
	hit_protection = 0.0
	pit_alerted = false
	camera.offset = Vector2.ZERO
	player.modulate.a = 1.0
	pulse_pickup.visible = weapon == 0
	pickup_label.visible = weapon == 0
	pending_boss_victory = false
	relay_online = false
	relay_hold = 0.0
	cargo_rail.cache_released = false
	cargo_rail.elapsed = 0.0
	cargo_rail.position = cargo_rail.launch
	for room in relay_lights:
		relay_lights[room].modulate = MINT if stage > room else Color.WHITE
	combat.reset(stage)
	combat.weapon = weapon
	sound.start_music()
	_set_bulkheads()
	finished = false
	hold_time = 0.0
	player.locked = false
	player.respawn(SPAWNS[checkpoint])
	camera.position.x = player.position.x
	camera.reset_smoothing()
	_set_gate(stage >= 3)
	_announce(message)
	_update_stage()

func _restart() -> void:
	var removed := true
	if level_select.active:
		level_select.dock_record.clear()
	elif FileAccess.file_exists(SAVE_PATH):
		removed = DirAccess.remove_absolute(SAVE_PATH) == OK
	JourneyProgress.clear()
	checkpoint_on_disk = false
	checkpoint = 0
	checkpoint_stage = 0
	saved_weapon = 0
	saved_scrap = 0
	_restore("NOTICE_RESTART" if removed else "NOTICE_RESTART_ERROR")

func _announce(message: String, args: Array = []) -> void:
	notice = message
	notice_args = args
	notice_timer = 3.8

func _update_stage() -> void:
	cargo_rail.powered = stage >= cargo_rail.required_step
	goal.text = tr(GOALS[stage] if stage < GOALS.size() else "GOAL_DONE")
	step_count.text = "%02d / 08" % mini(stage + 1, 8)
	for index in range(markers.size()):
		markers[index].modulate = MINT if index < stage else (Color.WHITE if index == stage else Color(0.78, 0.8, 0.81))
	queue_redraw()

func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or not is_instance_valid(goal):
		return
	_update_stage()
	for index in range(checkpoint_labels.size()):
		checkpoint_labels[index].text = tr("CHECKPOINT") % (index + 1)
	if is_instance_valid(language_picker):
		language_picker.select(LanguageSettings.LOCALES.find(TranslationServer.get_locale()))

func _process(delta: float) -> void:
	queue_redraw()
	notice_timer = maxf(0.0, notice_timer - delta)
	if notice_timer > 0.0:
		status.text = tr(notice) if notice_args.is_empty() else tr(notice) % notice_args
	elif checkpoint > 0:
		status.text = tr("CHECKPOINT_SAVED" if checkpoint_on_disk else "CHECKPOINT_SESSION") % checkpoint
	else:
		status.text = tr("CHECKPOINT_ENTRANCE")
	health_label.text = (tr("HEALTH_HUD") % [health, MAX_HEALTH]) + "    ·    " + (tr("WEAPON_HUD") % [weapon, scrap])
	if combat.charge_shots > 0:
		health_label.text += "    ·    " + tr("SUPPLY_CHARGE_COUNT") % combat.charge_shots
	boss_meter.visible = combat.boss_playing and not combat.boss_gone and not finished
	boss_label.visible = boss_meter.visible
	if boss_meter.visible:
		boss_meter.value = combat.boss_hp
		boss_label.text = tr("BOSS_OPEN" if combat.boss_open() else "BOSS_SHIELDED")
	hint.text = ""
	main_menu.visible = not finished
	if finished:
		return
	if stage == 7:
		hint.text = "GOAL_BOARD"
		return
	for bench in BENCHES:
		if _near(bench, 65.0):
			if weapon >= 3:
				hint.text = tr("MAX_POWER")
			else:
				hint.text = "PULSE_BENCH_OPEN"
			return
	if stage == 6:
		return
	if _near_service_relay():
		var progress := "  %d%%" % roundi(100.0 * relay_hold / 0.9) if relay_hold > 0.0 else ""
		hint.text = tr("RELAY_ONLINE") if relay_online else tr("RELAY_HOLD") + progress
		return
	if _near(TARGETS[stage], 86.0):
		if not combat.enemies.is_empty():
			hint.text = tr("CLEAR_FIRST") % combat.enemies.size()
		elif SERVICE_RELAYS.has(stage) and not relay_online:
			hint.text = tr("RELAY_REQUIRED")
		elif _ready_for_target():
			var action := "INTERACT_HOLD" if stage < 2 else "INTERACT_PRESS"
			var progress := "  %d%%" % roundi(100.0 * hold_time / 0.55) if stage < 2 and hold_time > 0.0 else ""
			hint.text = (tr(action) % tr(PROMPTS[stage])) + progress
	elif stage < 3 and _near(TARGETS[2], 86.0):
		hint.text = tr("GATE_NO_POWER")
	elif cargo_rail.powered and absf(player.position.x - cargo_rail.launch.x) < 90.0:
		hint.text = "STAGE_MOVING_DECK"


func _label(parent: Node, at: Vector2, extent: Vector2, content: String, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.size = extent
	label.text = content
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _world_text_style(label: Label) -> void:
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 8)

func _panel(parent: Node, rect: Rect2, tint: Color) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.border_color = Color("#475862")
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var header := _panel(canvas, Rect2(25, 21, 500, 111), Color("#101820ef"))
	_label(header, Vector2(17, 12), Vector2(420, 24), "DOCK_CHAPTER", 15, AMBER)
	_label(header, Vector2(17, 34), Vector2(420, 32), "DOCK_TITLE", 26, PAPER)
	goal = _label(header, Vector2(17, 75), Vector2(410, 22), "", 17, MINT)
	step_count = _label(header, Vector2(415, 14), Vector2(65, 24), "", 17, MINT)
	step_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	health_label = _label(canvas, Vector2(27, 142), Vector2(590, 30), "", 17, MINT)
	_world_text_style(health_label)
	boss_meter = ProgressBar.new()
	boss_meter.position = Vector2(562, 62)
	boss_meter.size = Vector2(440, 13)
	boss_meter.show_percentage = false
	boss_meter.max_value = Combat.BOSS_HEALTH
	boss_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var boss_fill := StyleBoxFlat.new()
	boss_fill.bg_color = Color("#ee7657")
	boss_meter.add_theme_stylebox_override("fill", boss_fill)
	canvas.add_child(boss_meter)
	boss_label = _label(canvas, Vector2(562, 30), Vector2(440, 28), "", 18, AMBER)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_text_style(boss_label)

	var languages := _panel(canvas, Rect2(1056, 21, 199, 79), Color("#101820ef"))
	_label(languages, Vector2(12, 8), Vector2(175, 20), "LANGUAGE", 14, MINT)
	language_picker = OptionButton.new()
	language_picker.position = Vector2(12, 35)
	language_picker.size = Vector2(175, 32)
	language_picker.focus_mode = Control.FOCUS_NONE
	for title in LanguageSettings.NAMES:
		language_picker.add_item(title)
	language_picker.select(LanguageSettings.LOCALES.find(TranslationServer.get_locale()))
	var settings: LanguageSettings = get_node("/root/Language")
	language_picker.item_selected.connect(settings.select)
	languages.add_child(language_picker)

	main_menu = Button.new()
	main_menu.position = Vector2(1056, 111)
	main_menu.size = Vector2(199, 32)
	main_menu.text = "TITLE_MENU"
	main_menu.focus_mode = Control.FOCUS_NONE
	main_menu.pressed.connect(func() -> void: get_tree().change_scene_to_file(JourneyProgress.TITLE_SCENE))
	canvas.add_child(main_menu)

	var footer := _panel(canvas, Rect2(25, 650, 1230, 46), Color("#101820f2"))
	_label(footer, Vector2(16, 12), Vector2(690, 25), "CONTROLS", 13, PAPER)
	status = _label(footer, Vector2(701, 12), Vector2(511, 25), "", 15, MINT)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint = _label(canvas, Vector2(290, 616), Vector2(700, 30), "", 19, PAPER)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_text_style(hint)

func _draw() -> void:
	Scenery.draw_view(self, 0, camera, Vector2(0, WORLD_WIDTH), combat.age)
	draw_rect(Rect2(0, 620, WORLD_WIDTH, 100), Color("#111925"))
	for zone in [Vector3(2320, 3525, .0), Vector3(3525, 5210, 1.0), Vector3(5210, 6580, 2.0), Vector3(6580, 9250, 3.0)]:
		var palette := [Color("#6f684b38"), Color("#854f3a40"), Color("#3d6d7848"), Color("#53618139")]
		draw_rect(Rect2(zone.x, 152, zone.y - zone.x, 438), palette[int(zone.z)])
	for index in [0, 1]:
		var pit := Rect2(450 if index == 0 else 1510, FLOOR, 125 if index == 0 else 140, 146)
		draw_rect(pit, Color("#0a1018"))
		draw_line(pit.position, pit.position + Vector2(0, 130), Color("#855a49"), 5.0)
		draw_line(pit.position + Vector2(pit.size.x, 0), pit.position + Vector2(pit.size.x, 130), Color("#855a49"), 5.0)
		for tooth in range(5):
			draw_line(pit.position + Vector2(13 + tooth * 21, 118), pit.position + Vector2(24 + tooth * 21, 132), Color("#6b4339"), 3.0)
	for x in [0, WORLD_WIDTH - EDGE_WALL_WIDTH]:
		draw_rect(Rect2(x, 145, EDGE_WALL_WIDTH, FLOOR - 145), Color("#293440"))
	# Overhead recess hides the door as it retracts.
	draw_rect(Rect2(2074, 167, 316, 116), Color("#19242d"))
	draw_rect(Rect2(2090, 247, 282, 36), Color("#465261"))
	draw_rect(Rect2(2191, 276, 10, 314), Color("#3d4954"))
	draw_rect(Rect2(2259, 276, 10, 314), Color("#3d4954"))
	draw_circle(Vector2(2230, 264), 8.0, MINT if stage >= 3 else Color("#e27759"))
	var line_color := MINT.darkened(0.55) if stage >= 2 else AMBER.darkened(0.62)
	draw_polyline(PackedVector2Array([Vector2(899, 477), Vector2(899, 426), Vector2(1815, 426), Vector2(1815, 571), Vector2(2085, 571)]), line_color, 3.0, true)
