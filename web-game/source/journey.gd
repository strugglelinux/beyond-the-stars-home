extends Node2D

const Pilot = preload("res://player.gd")
const Combat = preload("res://journey_combat.gd")
const DockAudio = preload("res://dock_audio.gd")
const Route = preload("res://journey_route.gd")
const Extension = preload("res://journey_extension.gd")
const ExpansionScenery = preload("res://expansion_scenery.gd")
const Progress = preload("res://journey_progress.gd")
const Departure = preload("res://dock_departure.gd")
const DEPARTURE_SCENE := preload("res://dock_departure.tscn")
const CoastalEpilogue = preload("res://coastal_epilogue.gd")
const HazardArt = preload("res://hazard_art.gd")
const Scenery = preload("res://chapter_scenery.gd")
const LateContent = preload("res://late_content.gd")
const StagePlatform = preload("res://stage_platform.gd")
const MiddleScenery = preload("res://middle_scenery.gd")
const PulseBench = preload("res://pulse_bench.gd")
const EarlyChapter = preload("res://early_chapter.gd")
const BossArt = preload("res://boss_machine_art.gd")
const Colossus = preload("res://colossus.gd")
const HydraAttack = Colossus.HydraAttack
const Archive = preload("res://archive_defense.gd")
const BOSS_HEALTH := {&"drill": 156, &"serpent": 156, &"twins": 344,
	&"archive": 96, &"skull": 288, &"command": 156, &"hydra": 192}
const TWIN_ARM_HEALTH := 68
const CORE_WINDOWS := {&"archive": Vector2(3.59, .46), &"skull": Vector2(3.19, .94),
	&"command": Vector2(3.21, .88), &"hydra": Vector2(3.19, .84)}
const MODULE_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
const FIELD_PERIOD := 4.7
const FIELD_WARNING := 1.23
const FIELD_START := 2.14
const FIELD_END := 2.81
const CROSSFIRE_HALF_PERIOD := 2.55
const CROSSFIRE_CHARGE := .71
const CROSSFIRE_FIRE := 1.43
const CROSSFIRE_SPEED := 510.0
const CROSSFIRE_LOW := Color("#fc9e63")
const CROSSFIRE_HIGH := Color("#88cbea")
const PLATFORM := preload("res://art/ENV_PLATFORM.png")
const COMMON_PROPS := ["ENV_CONSOLE", "ENV_DOOR", "CHR_BEACON", "BOSS_DRILL", "ENV_CRATE", "ENV_SAVE", "SH_SWALLOW"]
const FLOOR := 590.0
const WIDTH := 1600.0
const ARENA_WIDTH := 2240.0
const ARENA_ENTRY := 525.0
const TRACK_DELAY := 2.85
const TRACK_WARNING := .88
const TRACK_END := 1.24
const TRACK_COLOR := Color("#ffb387")
const ARENA_ZOOM := .90
const BOSS_ENTRY_X := 2070.0
const BOSS_ENTRY_TIME := 1.62
const START := Vector2(150, FLOOR)
const MAX_HP := 7
const SAFE := Color("#9ce7d9")
const ALERT := Color("#ff9e65")
const HEATERS := [160.0, 835.0, 1365.0]
const BENCH := Vector2(275, FLOOR)
const ROUTE_BENCH := Vector2(221, FLOOR)
const MAGNET_GAP := Vector2(510, 1155)
const MAGNET_PLATFORM := Vector2(741, 932)
const MAGNET_DECK_Y := FLOOR - 27.0
const MAGNET_CARGO_POSITION := Vector2((MAGNET_PLATFORM.x + MAGNET_PLATFORM.y) * .5, FLOOR - 4.0)
const VALVE_JETS := [
	Rect2(510, FLOOR - HazardArt.JET_HEIGHT, 54, HazardArt.JET_HEIGHT),
	Rect2(827, FLOOR - HazardArt.JET_HEIGHT, 62, HazardArt.JET_HEIGHT),
	Rect2(1179, FLOOR - HazardArt.JET_HEIGHT, 62, HazardArt.JET_HEIGHT),
]
const WATER_WARNING := 1.19
const WATER_START := 1.82
const WATER_STOP := 2.83
enum WaterJet { CLOSED, READY, WARNING, FIRING }
const SCANNER := Rect2(503, 496, 244, 43)
const JET_WARNING := 1.12
const JET_START := 1.85
const JET_STOP := 2.66
const ARC_WARNING := 1.91
const ARC_START := 2.70
const ARC_STOP := 3.83
const SWEEP_WARNING := .58
const SWEEP_START := 1.38
const SWEEP_STOP := 2.90
const SWEEP_PERIOD := 4.5
const SWEEP_LIMITS := Vector2(630, 1680)
const SWEEP_ENTRY_X := 1995.0
const SWEEP_ENTRY_TRIGGER := 360.0
const SWEEP_ENTRY_TIME := 1.12
const SWEEP_OVERDRIVE_STOP := 2.52
const SWEEP_VENT_SPACING := .42
const SWEEP_VENT_DURATION := .53
enum DrillAttack { CHARGE, CUTTERS, OVERDRIVE, VENTS }
const ARENA_WARNING := 1.55
const ARENA_START := 2.55
const ARENA_STOP := 3.17
const TWIN_SECOND_VOLLEY := 2.91
const TWIN_VOLLEY_STOP := 3.57
const SERPENT_BACKWASH := 3.37
const SERPENT_SECOND_WARNING := 2.73
const SERPENT_SECOND_START := 3.19
const SERPENT_SECOND_END := 3.55
const HYDRA_RETREAT := -1280.0 / ARENA_ZOOM
const HYDRA_VOLLEY := Vector3(.90, 2.02, 2.48)
const HYDRA_SECOND_FAN := 2.49
const HYDRA_REPEATED_FAN := Vector3(.90, 2.02, 2.98)
const HYDRA_RUSH := Vector3(.82, 1.76, 3.15)
const HYDRA_SHELL_SPEED := 1480.0

var index := 0
var room: Dictionary
var room_width := WIDTH
var battle_right := ARENA_WIDTH
var extension: Dictionary = {}
var extension_gate: CollisionShape2D
var extension_hatch: Sprite2D
var extension_beacon: Sprite2D
var room_left := 0.0
var retreat_barrier: CollisionShape2D
var retreat_lock: CollisionShape2D
var retreat_hatch: Sprite2D
var exit_point := Vector2(1480, FLOOR)
var tint: Color
var world: Node2D
var hazards: Node2D
var stage_platform: StagePlatform
var pressure_float: StagePlatform
var tide_relieved := false
var tide_vent_on_hold := false
var approach_beacon: Sprite2D
var cargo_relay := Rect2()
var operations: Dictionary
var optical_suppression := false
var archive_access_announced := false
var convoy_repaired := false
var port_signal_cut := false
var relay_breaks: Dictionary[Vector2, float] = {}
var pulse_bench: PulseBench
var pilot: Pilot
var combat: Combat
var sound: DockAudio
var camera: Camera2D
var weapon := 1
var health := MAX_HP
var protection := 0.0
var frost_time := 0.0
var warmth := 100.0
var scrap := 0
var saved_weapon := 1
var saved_scrap := 0
var loadout := 0
var saved_loadout := 0
var tuned_modules := 0
var unlocked_modules := 0
var module_notice := 0.0
var emp_seen := false
var emp_feedback := 0.0
var field_hazards: Array
var floor_gaps: Array
var objective := 0
var hold := 0.0
var clock := 0.0
var strike_x := 475.0
var colossus_clock := 0.0
var sweep_clock := 0.0
var sweep_entry := 0.0
var boss_entry := 0.0
var boss_health := 0
var twin_arms: Array[Sprite2D] = []
var twin_arm_health: Array[int] = []
var boss_flash := 0.0
var boss_motion := 0.0
var watch_x := 0.0
var watch_time := 0.0
var strike_time := -1.0
var strike_zone := Rect2()
var hydra_side := -1.0
var escape_timer := -1.0
var flying := false
var finished := false
var epilogue: CoastalEpilogue
var moving_room := false
var radio_key: String
var advice: Label
var heading: Label
var area: Label
var readout: Label
var threat_tip: Label
var gear_tip: Label
var prompt: Label
var radio: Label
var navigation: Node2D
var boss_panel: ColorRect
var boss_status: Label
var boss_meter: ProgressBar
var boss_fill: StyleBoxFlat
var evacuation_panel: ColorRect
var evacuation_status: Label
var flight: Departure
var door: Sprite2D
var stations: Array[Sprite2D] = []
var section_gates: Array[CollisionShape2D] = []
var section_gate_art: Array[Sprite2D] = []
var landmark: Sprite2D
var landmark_home := Vector2.ZERO
var machine_kind: StringName
var alternate: Sprite2D
var magnet_cargo: Sprite2D
var magnet_ready := false
var magnet_boarded := false
var mirror_angles: Array[int] = [0, 0]
var mirror_steps: Array = []
var scanner_zone := SCANNER
var heat_sources: Array = []
var alarm_raised := false
var message_choice := false
var post_boss_step := -1
var middle_snapshot: Dictionary = {}
var middle_beacon: Sprite2D
var evacuees: Array[Sprite2D] = []
var evac_goals: Array[float] = []


func _ready() -> void:
	Pilot.configure_input()
	weapon = Progress.tool_level()
	scrap = Progress.scrap_count()
	saved_weapon = weapon
	saved_scrap = scrap
	loadout = Progress.equipped_module()
	saved_loadout = loadout
	tuned_modules = Progress.tuned_modules()
	operations = Progress.operations()
	sound = DockAudio.new()
	add_child(sound)
	_build_interface()
	pulse_bench = PulseBench.new()
	add_child(pulse_bench)
	pulse_bench.purchased.connect(_buy_upgrade)
	var checkpoint := Progress.checkpoint()
	_load_room(clampi(checkpoint, 0, Route.ROOMS.size() - 1), Progress.post_boss_step(), Progress.middle_checkpoint())
	if checkpoint == Route.ROOMS.size():
		epilogue.finish()


func _load_room(next: int, defeated_at := -1, middle := {}) -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
		world = null
	if is_instance_valid(epilogue):
		remove_child(epilogue)
		epilogue.queue_free()
		epilogue = null
	finished = false
	post_boss_step = -1
	boss_panel.hide()
	evacuation_panel.hide()
	index = next
	room = Route.ROOMS[index]
	var restored_step: int = middle.get("step", -1)
	var approach: Array = room.get("tide_approach", room.get("convoy_prepare", room.get("shelter_prepare", [])))
	var at_approach: bool = (not approach.is_empty() and restored_step == approach[0]
		and (not room.has("shelter_prepare") or middle.get("near_bank", false)))
	var at_extension: bool = Extension.PROFILES.has(room["id"]) and bool(middle.get("extension", false)) and restored_step == room["tasks"].size()
	var at_salvage: bool = room.has("salvage_landing") and bool(middle.get("far_bank", false)) and restored_step in [3, 4]
	middle_snapshot = middle if at_extension or at_approach or at_salvage or (room.has("midpoint") and restored_step == room["midpoint"][0]) else {}
	extension = {}
	extension_gate = null
	extension_hatch = null
	extension_beacon = null
	middle_beacon = null
	stage_platform = null
	pressure_float = null
	approach_beacon = null
	tide_relieved = middle_snapshot.get("tide_relieved", false)
	tide_vent_on_hold = false
	optical_suppression = middle_snapshot.get("optical_suppression", false)
	archive_access_announced = false
	convoy_repaired = middle_snapshot.get("convoy_repaired", false)
	port_signal_cut = middle_snapshot.get("port_signal_cut", false)
	relay_breaks.clear()
	cargo_relay = room.get("cargo_relay", Rect2())
	if room["id"] == "E-01":
		_start_epilogue()
		return
	machine_kind = Route.MACHINES.get(room["id"], &"")
	if machine_kind != &"" and (defeated_at >= 0 or (middle.get("extension", false) and restored_step == room["tasks"].size())):
		post_boss_step = room["tasks"].size() - 1
	var base_width := float(room.get("width", ARENA_WIDTH if machine_kind != &"" else WIDTH))
	room_width = base_width
	battle_right = minf(base_width, ARENA_WIDTH)
	room_left = float(roundi(HYDRA_RETREAT)) if machine_kind == &"hydra" else 0.0
	if Extension.PROFILES.has(room["id"]):
		room_width = 2.0 * base_width - room_left
		extension = Extension.build(room["id"], float(room.get("extension_start", base_width - 92.0)), room_width, FLOOR)
	retreat_barrier = null
	retreat_lock = null
	retreat_hatch = null
	twin_arms.clear()
	twin_arm_health.clear()
	hydra_side = -1.0
	exit_point = Vector2(room_width - 120, FLOOR)
	field_hazards = Route.FIELD_HAZARDS.get(room["id"], [])
	floor_gaps = room.get("gaps", [Vector2(655, 805)] if _has("gap") else [])
	if _has("magnet"):
		floor_gaps = [MAGNET_GAP] + floor_gaps
	floor_gaps = floor_gaps + extension.get("gaps", [])
	unlocked_modules = 0
	for i in range(index):
		if Route.ROOMS[i]["id"] in Route.MODULE_ROOMS:
			unlocked_modules += 1
	var middle_step: int = middle_snapshot.get("step", 0)
	if middle_step > 0 and room["id"] in Route.MODULE_ROOMS:
		unlocked_modules += 1
	loadout = mini(loadout, unlocked_modules)
	module_notice = 0.0
	emp_feedback = 0.0
	gear_tip.text = ""
	prompt.text = ""
	tint = Route.CHAPTERS[room["chapter"]][1]
	clock = 0.0
	colossus_clock = 0.0
	sweep_clock = 0.0
	sweep_entry = 0.0
	boss_entry = 0.0
	boss_flash = 0.0
	boss_motion = 0.0
	watch_x = START.x
	watch_time = 0.0
	strike_time = -1.0
	strike_zone = Rect2()
	strike_x = 475.0
	escape_timer = -1.0
	health = MAX_HP
	warmth = 100.0
	protection = 0.0
	frost_time = 0.0
	hold = 0.0
	objective = maxi(middle_step, post_boss_step)
	stations.clear()
	section_gates.clear()
	section_gate_art.clear()
	evacuees.clear()
	evac_goals.clear()
	mirror_steps = room.get("mirror_steps", [1, 2])
	mirror_angles.resize(mirror_steps.size())
	mirror_angles.fill(0)
	if _has("mirrors"):
		for completed_step in range(mini(objective, mirror_angles.size())):
			mirror_angles[completed_step] = mirror_steps[completed_step]
	scanner_zone = room.get("scanner", SCANNER)
	heat_sources = room.get("heaters", HEATERS) + extension.get("heaters", [])
	alarm_raised = false
	message_choice = middle_snapshot.get("message_choice", false)
	alternate = null
	magnet_cargo = null
	magnet_ready = false
	magnet_boarded = false
	world = Node2D.new()
	add_child(world)
	world.draw.connect(_draw_background)
	Scenery.add_landmarks(world, room["id"], FLOOR)
	var feature: String = room["landmark"]
	landmark = null
	boss_health = BOSS_HEALTH.get(machine_kind, 0)
	if machine_kind != &"":
		var rect := BossArt.hull_rect(machine_kind)
		landmark = Sprite2D.new()
		landmark.texture = BossArt.HULLS[machine_kind]
		landmark.z_index = 1
		landmark.scale = rect.size / landmark.texture.get_size()
		landmark.position = Vector2(1120, FLOOR) + rect.get_center()
		landmark_home = landmark.position
		landmark.position.x = SWEEP_ENTRY_X if machine_kind == &"drill" else BOSS_ENTRY_X
		if post_boss_step >= 0:
			boss_health = 0
			landmark.position = landmark_home
			landmark.modulate = Color("#6f8290")
		world.add_child(landmark)
		if machine_kind == &"twins":
			for texture: Texture2D in BossArt.TWIN_ARMS:
				var limb := Sprite2D.new()
				limb.texture = texture
				limb.show_behind_parent = true
				limb.visible = post_boss_step < 0
				landmark.add_child(limb)
				twin_arms.append(limb)
				twin_arm_health.append(TWIN_ARM_HEALTH if post_boss_step < 0 else 0)
	elif not feature.is_empty():
		landmark = _prop(feature, Vector2(room.get("landmark_x", 873.0), FLOOR), Vector2(295, 208))
		landmark.modulate = Color(1, 1, 1, .74)
		landmark_home = landmark.position
	if _has("magnet"):
		magnet_cargo = _prop("ENV_CRATE", Vector2(MAGNET_GAP.x - 35, 455), Vector2(130, 93))
		if middle_step > 0:
			magnet_cargo.position = MAGNET_CARGO_POSITION
			_set_magnet_deck()
	var left := room_left
	for gap: Vector2 in floor_gaps:
		_deck(left, gap.x, FLOOR)
		left = gap.y
	_deck(left, room_width, FLOOR)
	if not extension.is_empty():
		var bank: Vector2 = extension["entry"]
		extension_beacon = _prop("ENV_SAVE", bank, Vector2(52, 70))
		extension_beacon.modulate = SAFE if at_extension else Color("#688b9b")
		extension_gate = _solid(Rect2(bank.x + 85, 0, 48, FLOOR), false)
		extension_gate.disabled = at_extension
		extension_hatch = _prop("ENV_DOOR", bank + Vector2(109, -142), Vector2(126, 305))
		extension_hatch.modulate = SAFE if at_extension else ALERT.lightened(.37)
		if at_extension:
			extension_hatch.position.y = -170.0
		for tread: Vector3 in extension["ledges"]:
			_deck(tread.x, tread.y, tread.z, true)
	if room.has("platform"):
		stage_platform = StagePlatform.new()
		stage_platform.configure(room["platform"], objective)
		stage_platform.cache_released = middle_snapshot.get("platform_cache", false)
		if room.has("optical_switch"):
			stage_platform.powered = stage_platform.powered and not optical_suppression
		if room.has("convoy_blocker"):
			stage_platform.one_way_trip = true
			if middle_step > 0:
				stage_platform.position = stage_platform.berth
				stage_platform.elapsed = stage_platform.period
		world.add_child(stage_platform)
	if room.has("pressure_float"):
		pressure_float = StagePlatform.new()
		pressure_float.configure(room["pressure_float"], objective)
		pressure_float.cache_released = true
		pressure_float.powered = pressure_float.powered and not tide_relieved
		world.add_child(pressure_float)
		for tread: Vector3 in room["tide_low_decks"]:
			_deck(tread.x, tread.y, tread.z, true)
		var high_tread: Vector3 = room["tide_high_deck"]
		_deck(high_tread.x, high_tread.y, high_tread.z, true)
	var left_wall := _solid(Rect2(-20, 0, 48, FLOOR), false)
	if machine_kind == &"hydra":
		retreat_barrier = left_wall
		_solid(Rect2(room_left - 20, 0, 48, FLOOR), false)
		if post_boss_step < 0:
			var lock_x: float = room["retreat_lock"][1]
			retreat_lock = _solid(Rect2(lock_x - 22, 0, 44, FLOOR), false)
			retreat_hatch = _prop("ENV_DOOR", Vector2(lock_x, FLOOR), Vector2(136, 315))
			retreat_hatch.modulate = ALERT.lightened(.35)
	_solid(Rect2(room_width - 24, 0, 45, FLOOR), false)
	for gate: Vector2i in room.get("gates", []):
		var collider := _solid(Rect2(gate.x - 30, 0, 60, FLOOR), false)
		collider.disabled = post_boss_step >= 0 if section_gates.size() == room.get("victory_gate", -1) else objective >= gate.y
		section_gates.append(collider)
		var hatch := _prop("ENV_DOOR", Vector2(gate.x, FLOOR), Vector2(148, 380))
		hatch.scale.y = 320.0 / hatch.texture.get_height()
		hatch.position.y = -170.0 if collider.disabled else FLOOR - 138.0
		hatch.modulate = SAFE if collider.disabled else ALERT.lightened(.37)
		section_gate_art.append(hatch)
	for ledge: Vector3 in room.get("ledges", []):
		_deck(ledge.x, ledge.y, ledge.z)
	for ledge: Vector3 in room.get("one_way_ledges", []):
		_deck(ledge.x, ledge.y, ledge.z, true)
	for tread: Vector3 in room.get("cargo_treads", []):
		_deck(tread.x, tread.y, tread.z, true)
	if room.has("prototype_cover"):
		_solid(room["prototype_cover"], true)
	if room.has("convoy_shooting_deck"):
		var shooting_deck: Vector3 = room["convoy_shooting_deck"]
		_deck(shooting_deck.x, shooting_deck.y, shooting_deck.z, true)
	if room.has("optical_switch"):
		_prop("ENV_CONSOLE", room["optical_switch"], Vector2(60, 68)).modulate = SAFE
	if room.has("buffer_station"):
		_prop("IT_CORE", room["buffer_station"], Vector2(43, 61)).modulate = Color("#83a2aa")
	for task: Array in room["tasks"]:
		if machine_kind != &"" and stations.size() < room["tasks"].size() - 1 and not (room.get("manual_start", false) and stations.is_empty()):
			stations.append(null)
			continue
		var at: Vector2 = task[0]
		if machine_kind == &"" and at.y < FLOOR:
			_deck(at.x - 84, at.x + 84, at.y)
		stations.append(_prop(task[2], at, _prop_size(task[2])))
	for completed_step in range(objective):
		if is_instance_valid(stations[completed_step]) and not (
				completed_step == 1 and room.has("alternate") and operations.get("corona_route", "") == "uplink"):
			stations[completed_step].modulate = SAFE
	if room.has("alternate"):
		var branch: Array = room["alternate"]
		var branch_at: Vector2 = branch[0]
		_deck(branch_at.x - 92, branch_at.x + 92, branch_at.y)
		alternate = _prop(branch[2], branch_at, _prop_size(branch[2]))
		if objective >= 2 and operations.get("corona_route", "") == "uplink":
			alternate.modulate = SAFE
	var exit_offset := Vector2.ZERO if room.has("exit_lift") else Vector2(39, 0)
	door = _prop("ENV_DOOR", exit_point + exit_offset, Vector2(146, 170))
	if _has("cold"):
		for x: float in heat_sources:
			_prop("ENV_CONSOLE", Vector2(x, FLOOR), Vector2(62, 64)).modulate = ALERT
	if machine_kind == &"" and (_has("patrol") or room.has("width")):
		_prop("ENV_CONSOLE", BENCH if _has("patrol") else ROUTE_BENCH, Vector2(64, 65)).modulate = SAFE
	var checkpoint_at := START
	if room.has("midpoint"):
		checkpoint_at = room["midpoint"][1]
		if at_salvage:
			checkpoint_at = room["salvage_commit"] if restored_step == 4 else room["salvage_landing"]
		middle_beacon = _prop("ENV_SAVE", checkpoint_at, Vector2(62, 80))
		middle_beacon.modulate = SAFE if at_salvage or (middle_step == room["midpoint"][0] and not at_approach) else Color("#688b9b")
	if not approach.is_empty():
		approach_beacon = _prop("ENV_SAVE", approach[1] + Vector2(62, 0), Vector2(46, 61))
		approach_beacon.modulate = SAFE if middle_step >= approach[0] else Color("#688b9b")
	pilot = Pilot.new()
	pilot.position = START
	pilot.low_gravity_chambers = room.get("low_gravity", [])
	pilot.sealed_gear = room["chapter"] == 1
	pilot.thermal_gear = room["chapter"] == 4
	pilot.buffer_installed = operations.get("buffer", false)
	pilot.buffer_charged = pilot.buffer_installed
	if at_extension:
		pilot.position = extension["entry"]
		door.modulate = SAFE
	elif post_boss_step >= 0 and objective == stations.size() - 1:
		var final_control: Vector2 = room["tasks"].back()[0]
		pilot.position = room.get("victory_spawn", final_control - Vector2(145, 0))
	elif at_approach:
		pilot.position = approach[1]
	elif middle_step > 0:
		pilot.position = checkpoint_at
	pilot.floor_snap_length = 6.0
	pilot.z_index = 2
	world.add_child(pilot)
	pilot.configure_hitbox()
	pilot.footfall.connect(sound.play_step)
	pilot.jumped.connect(sound.play_takeoff)
	pilot.landed.connect(sound.play_landing)
	camera = Camera2D.new()
	camera.zoom = Vector2.ONE * (ARENA_ZOOM if machine_kind != &"" else float(room.get("view_scale", 1.0)))
	camera.position = Vector2(640, 360) / camera.zoom.x
	camera.limit_left = 0
	camera.limit_right = int(room_width)
	camera.limit_top = -48 if machine_kind != &"" else 0
	camera.limit_bottom = camera.limit_top + roundi(720 / camera.zoom.y)
	camera.position.y += camera.limit_top
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7
	world.add_child(camera)
	camera.make_current()
	if post_boss_step >= 0 or middle_step > 0:
		var half_view := 640.0 / camera.zoom.x
		camera.position.x = clampf(pilot.position.x, half_view, room_width - half_view)
		camera.reset_smoothing()
	hazards = Node2D.new()
	hazards.z_index = 1
	world.add_child(hazards)
	hazards.draw.connect(_draw_hazards)
	combat = Combat.new()
	combat.dock_hazards = false
	combat.field_right = room_width
	combat.z_index = 2
	combat.pilot = pilot
	combat.damaged.connect(_damage)
	combat.chilled.connect(func() -> void: frost_time = 1.25)
	combat.emp_interrupted.connect(_show_emp_success)
	combat.salvaged.connect(func() -> void: scrap += 1)
	combat.enemy_defeated.connect(_update_objective)
	combat.repaired.connect(func() -> void:
		health = mini(MAX_HP, health + 2)
		radio_key = "SUPPLY_REPAIR_NOTICE")
	combat.pulse_fired.connect(sound.play_pulse)
	combat.laser_fired.connect(sound.play_laser)
	combat.cannon_fired.connect(sound.play_cannon)
	combat.exploded.connect(sound.play_explosion)
	combat.arena_hit.connect(_hit_arena_boss)
	combat.arena_part_hit.connect(_hit_twin_arm)
	combat.relay_hit.connect(_hit_relay)
	world.add_child(combat)
	combat.arena_target = _boss_target()
	combat.loadout = loadout
	combat.weapon = weapon
	combat.tuned_modules = tuned_modules
	combat.convoy_blocker_x = room.get("convoy_blocker", -1.0)
	combat.separate_health_bars = room["id"] == "06-5"
	combat.track_defeats = room.has("midpoint")
	var cleared: Variant = middle_snapshot.get("defeated", PackedStringArray())
	if cleared is PackedStringArray or cleared is Array:
		combat.defeated_ids = PackedStringArray(cleared)
		if room["id"] == "03-1A":
			for defeated_index in combat.defeated_ids.size():
				var old_id: String = combat.defeated_ids[defeated_index]
				combat.defeated_ids[defeated_index] = Extension.SALVAGE_DEFEAT_IDS.get(old_id, old_id)
		combat.defeated_count = combat.defeated_ids.size()
	if at_extension:
		combat.deploy(extension["encounter"])
	else:
		combat.deploy(Route.ENCOUNTERS.get(room["id"], []))
	if _has("valves") and objective >= 3:
		combat.enemies = combat.enemies.filter(func(enemy: Dictionary) -> bool: return not enemy["turret"])
	if not at_extension and ((middle_step == 3 and room["id"] in ["06-2", "06-3A"])
			or (middle_step > 0 and (room.has("tide_approach") or room.get("prototype_checkpoint", false) or room.get("late_checkpoint", false)))):
		for step in range(1, middle_step + 1):
			_deploy_wave(step)
		if tide_relieved:
			combat.cut_pump_power(room["pump_cut"][0], room["pump_cut"][1])
	if middle_step == 1 and cargo_relay.has_area() and combat.enemies.any(func(enemy: Dictionary) -> bool:
		return enemy["kind"] == &"cargo_turret"):
		combat.relay_target = cargo_relay
	if at_approach and room.has("convoy_prepare"):
		_deploy_wave(middle_step)
	if room["id"] == "05-2" and middle_step >= 2:
		_start_evacuation(1, "CHR_LAN", 408.0, 1075.0)
		evacuees[0].position.x = evac_goals[0]
		evacuees[0].hide()
	if room.has("retreat_lock") and post_boss_step < 0:
		combat.relay_target = room["retreat_lock"][0]
	if room.has("port_relays") and middle_step == 2:
		_deploy_wave(2)
		_arm_port_relay()
	if room.has("convoy_blocker") and middle_step == _escort_step():
		var convoy: Array = room["evacuation"]
		_start_evacuation(convoy[1], convoy[2], convoy[3], convoy[4])
		for member in evacuees.size():
			evacuees[member].position.x = evac_goals[member]
			evacuees[member].hide()
	for hazard: Array in field_hazards:
		if hazard[1] == &"crossfire":
			var zone: Rect2 = hazard[0]
			for high: bool in [true, false]:
				combat.deploy_crossfire(_crossfire_muzzle(zone, high), zone.end.y, high)
	sound.start_music()
	radio_key = "JOURNEY_BOSS_RESTORED" if post_boss_step >= 0 else (
		("REVIEW_MIDPOINT_RESTORED" if room["id"] == "03-1A" else "STAGE_CHECKPOINT_RESUME") if middle_step > 0 else room["radio"])
	if at_approach and not room.has("shelter_prepare"):
		radio_key = "CONVOY_PREPARED" if room.has("convoy_prepare") else "TIDE_APPROACH_READY"
	elif middle_step > 0 and room.has("tide_approach"):
		radio_key = "TIDE_MERGE_LOW_RESUME" if tide_relieved else "TIDE_MERGE_HIGH_RESUME"
	EarlyChapter.configure(self)
	if at_extension:
		radio_key = "EXTENSION_RESTORED"
	elif at_salvage:
		radio_key = "SALVAGE_FAR_RESTORED"
	heading.text = Route.CHAPTERS[room["chapter"]][0] if machine_kind == &"" else "TEST_BOSS_GROUP"
	area.text = "%s · %s" % [room["id"], tr(room["name"])]
	_update_objective()
	if room["chapter"] >= 4 and room["id"] != "05-3A":
		var content := LateContent.new()
		content.configure(self)
		world.add_child(content)


func _has(flag: String) -> bool:
	return flag in room["flags"].split(" ", false)


func _prop(name: String, at: Vector2, size: Vector2) -> Sprite2D:
	var folder := "res://art/" if name in COMMON_PROPS else "res://art/journey/"
	var texture := load(folder + name + ".png") as Texture2D
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.scale = Vector2.ONE * minf(size.x / texture.get_width(), size.y / texture.get_height())
	sprite.position = at - Vector2(0, texture.get_height() * sprite.scale.y * .43)
	world.add_child(sprite)
	return sprite


func _prop_size(name: String) -> Vector2:
	if name.begins_with("CHR_"):
		return Vector2(110, 150)
	if name == "SH_SUB" or name == "ENV_GATE":
		return Vector2(190, 140)
	return Vector2(106, 108)


func _solid(rect: Rect2, one_way: bool) -> CollisionShape2D:
	var body := StaticBody2D.new()
	if one_way:
		body.collision_layer = Pilot.PLATFORM_LAYER
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collision.shape = shape
	collision.position = rect.get_center()
	collision.one_way_collision = one_way
	body.add_child(collision)
	world.add_child(body)
	return collision


func _deck(left: float, right: float, y: float, raised := false) -> void:
	var one_way := raised or y < FLOOR
	_solid(Rect2(left, y, right - left, 30.0), one_way)
	var count := ceili((right - left) / 155)
	for tile in range(count):
		var span := (right - left) / count
		var sprite := Sprite2D.new()
		sprite.texture = PLATFORM
		sprite.offset = PLATFORM.get_size() * .5 - Vector2(256, 87.07)
		if one_way:
			StagePlatform.trim_fixed_deck(sprite)
		sprite.position = Vector2(left + (tile + .5) * span, y)
		sprite.scale = Vector2(span / (4.0 * 106.24), 70.0 / 106.24)
		sprite.modulate = tint.lerp(Color.WHITE, .79)
		world.add_child(sprite)


func _physics_process(delta: float) -> void:
	if moving_room or flying or finished or is_instance_valid(epilogue) or not is_instance_valid(pilot):
		return
	var previous_attack := _arena_phase()
	var hold_pattern := strike_time >= 0.0
	clock += delta
	if not hold_pattern and (Colossus.available(machine_kind) or machine_kind in [&"archive", &"hydra"]) and _in_arena():
		var tempo := 1.0
		if machine_kind == &"skull" and objective > 0:
			tempo = 1.36 if _boss_half_health() else 1.18
		elif machine_kind == &"command" and objective > 0:
			tempo = 1.19
		elif machine_kind == &"hydra" and objective > 0 and _boss_half_health():
			tempo = 1.17
		elif machine_kind in [&"serpent", &"twins", &"archive"] and objective > 0 and _boss_half_health():
			tempo = 1.12
		colossus_clock += delta * tempo
	protection = maxf(0.0, protection - delta)
	frost_time = maxf(0.0, frost_time - delta)
	module_notice = maxf(0.0, module_notice - delta)
	emp_feedback = maxf(0.0, emp_feedback - delta)
	pilot.speed_scale = .64 if frost_time > 0.0 else 1.0
	pilot.modulate = Color("#b9e5ff") if frost_time > 0.0 else Color.WHITE
	pilot.modulate.a = .52 if protection > 0.0 and int(clock * 18) % 2 == 0 else 1.0
	var half_view := 640.0 / camera.zoom.x
	var lookahead := 0.0
	if machine_kind == &"drill" and boss_health > 0 and sweep_entry > 0.0 and sweep_clock < SWEEP_START:
		lookahead = clampf(pilot.position.x - 110.0, 0.0, 500.0)
		lookahead *= 1.0 - smoothstep(SWEEP_WARNING, SWEEP_START, sweep_clock)
	elif boss_health > 0 and boss_entry > 0.0 and boss_entry < BOSS_ENTRY_TIME:
		lookahead = clampf(pilot.position.x - 110.0, 0.0, 390.0)
		lookahead *= 1.0 - smoothstep(.98, BOSS_ENTRY_TIME, boss_entry)
	camera.position.x = clampf(pilot.position.x, camera.limit_left + half_view + lookahead, room_width - half_view)
	if boss_health > 0:
		if hold_pattern:
			boss_motion = 0.0
		elif machine_kind == &"drill":
			_tick_drill(delta)
		elif boss_entry < BOSS_ENTRY_TIME and colossus_clock == 0.0:
			_tick_boss_entry(delta)
		elif machine_kind == &"hydra":
			_tick_hydra(previous_attack, delta)
		else:
			_tick_arena_movement(delta)
		boss_flash = maxf(0.0, boss_flash - delta)
		landmark.modulate = Color("#ffce95") if boss_flash > 0.0 else Color.WHITE
		if _boss_fighting():
			while objective < stations.size() - 1:
				_finish_objective(room["tasks"][objective], false)
			_tick_tracking_strike(delta)
	combat.arena_target = _boss_target()
	combat.arena_parts.clear()
	if machine_kind == &"twins" and boss_health > 0 and _in_arena():
		for arm in twin_arms.size():
			combat.arena_parts.append(_twin_arm_rect(arm) if twin_arm_health[arm] > 0 else Rect2())
	_tick_convoy()
	if is_instance_valid(stage_platform) and pilot.is_on_floor() and stage_platform.release_cache(pilot.position):
		combat.drop_supply(pilot.position - Vector2(0, 24), Combat.Supply.CHARGE)
	combat.can_repair = health < MAX_HP
	combat.tick(delta, -1, 0 if _has("quiet") else weapon)
	EarlyChapter.tick(self, delta)
	camera.offset = Vector2(sin(clock * 78), cos(clock * 62)) * combat.shake
	_tick_hazards(delta)
	_tick_evacuation(delta)
	if not hold_pattern and machine_kind != &"hydra" and _in_arena():
		var phase := _arena_phase()
		var window := _arena_window(phase)
		if previous_attack < window.x and phase >= window.x:
			sound.play_drill_attack(landmark.position, &"windup")
		if previous_attack < window.y and _striking():
			if machine_kind == &"archive" and _archive_attack() == Archive.Attack.PRISM:
				_fire_archive_prism()
			elif _colossus_fires_shells():
				_fire_colossus_shells()
			else:
				if machine_kind == &"archive":
					_play_arena_attack(combat.arena_target)
				for zone in _arena_zones():
					if machine_kind != &"archive":
						_play_arena_attack(zone)
					var impact := Vector2(zone.get_center().x, zone.end.y - 10.0)
					combat.burst(impact, _arena_color(), 15, 180)
					combat.pulse_ring(impact, _arena_color(), 42.0)
		_tick_colossus_followup(previous_attack, phase)
		if is_instance_valid(landmark) and not Colossus.available(machine_kind):
			landmark.position.y = landmark_home.y - 8.0 * sin(clampf((_arena_phase() - ARENA_WARNING) / 1.0, 0.0, 1.0) * PI)
	if health <= 0 or pilot.position.y > 748.0:
		if health > 0:
			sound.play_trap(&"pit")
		call_deferred("_recover")
		moving_room = true
		return
	sound.start_music()
	_tick_interaction(delta)
	_tick_middle_checkpoint()
	_tick_extension_checkpoint()
	hazards.queue_redraw()


func _process(_delta: float) -> void:
	if is_instance_valid(epilogue):
		return
	if flying:
		return
	if moving_room and room.has("exit_lift") and is_instance_valid(hazards):
		hazards.queue_redraw()
	if moving_room or finished or not is_instance_valid(world):
		return
	world.queue_redraw()
	navigation.queue_redraw()
	_update_boss_hud()
	radio.text = tr(radio_key)
	threat_tip.text = _threat_key()
	readout.text = tr("HEALTH_HUD") % [health, MAX_HP]
	readout.text += "    ·    " + tr("WEAPON_HUD") % [weapon, scrap]
	if unlocked_modules > 0:
		readout.text += "    ·    %d  %s" % [loadout + 1, tr(Combat.GEAR_KEYS[loadout])]
	if combat.charge_shots > 0:
		readout.text += "    ·    " + tr("SUPPLY_CHARGE_COUNT") % combat.charge_shots
	if emp_feedback > 0.0:
		gear_tip.text = tr("REVIEW_EMP_SUCCESS")
	elif room["id"] == "03-3" and objective == 1 and not emp_seen and pilot.position.x < 1260.0:
		gear_tip.text = tr("REVIEW_EMP_READY") if loadout == 3 else tr("REVIEW_EMP_SWITCH")
	elif module_notice > 0.0:
		gear_tip.text = tr("GEAR_UNLOCKED") % [tr(Combat.GEAR_KEYS[unlocked_modules]), unlocked_modules + 1]
	elif unlocked_modules > 0:
		var choices := PackedStringArray()
		for i in range(unlocked_modules + 1):
			var suffix := " +" if tuned_modules & (1 << i) else ""
			choices.append("%d %s%s" % [i + 1, tr(Combat.GEAR_KEYS[i]), suffix])
		gear_tip.text = "    ·    ".join(choices)
	if _has("cold"):
		readout.text += "    ·    " + tr("JOURNEY_WARMTH") % roundi(warmth)
	if frost_time > 0.0:
		readout.text += "    ·    " + tr("JOURNEY_CHILLED")
	evacuation_panel.visible = not evacuees.is_empty() and room["id"] in ["05-3A", "06-5"]
	if evacuation_panel.visible:
		evacuation_status.text = tr("JOURNEY_GROUPS") % [_evacuated(), evacuees.size()]
		if escape_timer >= 0.0:
			evacuation_status.text += "\n" + tr("JOURNEY_TIME") % ceili(escape_timer)
	elif not evacuees.is_empty():
		readout.text += "    ·    " + tr("JOURNEY_GROUPS") % [_evacuated(), evacuees.size()]
	if pilot.in_low_gravity():
		readout.text += "    ·    " + tr("GEAR_LOW_GRAVITY")
	if pilot.buffer_installed:
		readout.text += "    ·    " + tr("GEAR_BUFFER_READY" if pilot.buffer_charged else "GEAR_BUFFER_SPENT")
	if room.has("route_coverage") and str(operations.get("corona_route", "")) in ["uplink", "perimeter"]:
		readout.text += "    ·    " + tr("ROUTE_UPLINK_ACTIVE" if operations["corona_route"] == "uplink" else "ROUTE_PERIMETER_ACTIVE")


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and is_instance_valid(world) and is_instance_valid(combat):
		area.text = "%s · %s" % [room["id"], tr(room["name"])]
		_update_objective()


func _update_boss_hud() -> void:
	boss_panel.visible = boss_health > 0 and (_in_arena() or _sweep_engaged() or boss_entry > 0.0)
	if not boss_panel.visible:
		return
	var shielded := not _boss_fighting() or (_sweep_phase() < SWEEP_STOP if machine_kind == &"drill"
		else CORE_WINDOWS.has(machine_kind) and not _core_open())
	boss_status.text = "JOURNEY_BOSS_ARMOR" if shielded else "JOURNEY_BOSS_EXPOSED"
	boss_fill.bg_color = ALERT if shielded else SAFE
	boss_meter.max_value = BOSS_HEALTH[machine_kind]
	boss_meter.value = boss_health


func _threat_key() -> String:
	if machine_kind != &"" and (boss_health == 0 or _waiting_for_drill_start()):
		return ""
	if strike_time >= 0.0:
		return "JOURNEY_TRACKED_STRIKE"
	if machine_kind == &"hydra":
		return ""
	if _serpent_second_geyser() and _arena_phase() >= SERPENT_SECOND_WARNING and _arena_phase() < SERPENT_SECOND_END:
		return "TIDEMAW_SECOND_GEYSER"
	if (machine_kind == &"serpent" and _in_arena()
			and Colossus.move(machine_kind, colossus_clock) == &"laser" and _arena_phase() >= ARENA_STOP):
		return "JOURNEY_TIDEMAW_BACKWASH"
	if _sweep_engaged() and _sweep_phase() >= SWEEP_WARNING and _sweep_phase() < SWEEP_STOP:
		match _sweep_attack():
			DrillAttack.CUTTERS:
				return "JOURNEY_DRILL_CUTTERS"
			DrillAttack.VENTS:
				return "JOURNEY_DRILL_VENTS"
			DrillAttack.OVERDRIVE:
				return "JOURNEY_DRILL_OVERDRIVE"
	if (_has("strike") or _has("sweep")) and objective < stations.size() and pilot.position.x >= 300:
		if machine_kind == &"archive":
			if _core_open():
				return "JOURNEY_ARCHIVE_OPEN"
			var phase := _arena_phase()
			var window := _arena_window(phase)
			if phase >= window.x and phase < window.z:
				return Archive.TIPS[_archive_attack()]
		if machine_kind in [&"skull", &"command"] and _core_open():
			return "JOURNEY_SKULL_OPEN" if machine_kind == &"skull" else "JOURNEY_ARCHIVE_OPEN"
		if machine_kind == &"command" and Colossus.move(machine_kind, colossus_clock) == &"rift":
			var phase := _arena_phase()
			var window := _arena_window(phase)
			if phase >= window.x and phase < window.z:
				return "COLOSSUS_RIFT"
		if Colossus.available(machine_kind) and _arena_phase() >= _arena_warning() and _arena_phase() < ARENA_STOP:
			var attack := Colossus.move(machine_kind, colossus_clock)
			if attack != &"crossfire":
				if machine_kind == &"skull" and attack == &"wave":
					return "LATE_SKULL_REHEARSAL"
				var name := tr("COLOSSUS_" + String(attack).to_upper())
				if machine_kind == &"twins" and attack == &"ram":
					return tr("COLOSSUS_HEAD") % [Colossus.slot(machine_kind, colossus_clock) + 1, name]
				return name
		return "JOURNEY_ARENA_" + room["id"].replace("-", "_")
	var key := ""
	var distance := 370.0
	for enemy in combat.enemies:
		if enemy.get("offline", false):
			continue
		var range_x := absf(Vector2(enemy["pos"]).x - pilot.position.x)
		if range_x < distance:
			distance = range_x
			var weapon_id: int = enemy.get("weapon", 0)
			key = "JOURNEY_ELITE_%d" % weapon_id if weapon_id > 0 else "JOURNEY_ENEMY_" + String(enemy["kind"]).to_upper()
	return key


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(epilogue):
		return
	if not moving_room and not flying and not finished and unlocked_modules > 0:
		var slot := -1
		if event is InputEventKey and event.pressed and not event.echo:
			slot = MODULE_KEYS.find(event.keycode)
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_DPAD_LEFT:
				slot = posmod(loadout - 1, unlocked_modules + 1)
			elif event.button_index == JOY_BUTTON_DPAD_RIGHT:
				slot = (loadout + 1) % (unlocked_modules + 1)
		if slot >= 0 and slot <= unlocked_modules:
			loadout = slot
			combat.loadout = slot
			get_viewport().set_input_as_handled()
			return
	if not moving_room and not flying and not finished and event.is_action_pressed("restore_checkpoint", false):
		get_viewport().set_input_as_handled()
		_recover()
	elif event.is_action_pressed("skip_departure", false):
		var window := get_window()
		if event is InputEventKey and window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
			get_viewport().set_input_as_handled()
			window.mode = Window.MODE_WINDOWED


func _near(at: Vector2, width := 72.0) -> bool:
	return absf(pilot.position.x - at.x) < width and absf(pilot.position.y - at.y) < 43.0


func _show_emp_success() -> void:
	if room["id"] == "03-3" and objective == 1 and not emp_seen:
		emp_seen = true
		emp_feedback = 3.8


func _pump_cut_available() -> bool:
	return room.has("pump_cut") and objective == room["pump_cut"][0]


func _tick_middle_checkpoint() -> void:
	if not is_instance_valid(middle_beacon) or protection > .84 or not pilot.is_on_floor():
		return
	var midpoint: Array = room["midpoint"]
	if room.has("convoy_prepare"):
		var prepare: Array = room["convoy_prepare"]
		if (objective == prepare[0] and middle_snapshot.is_empty() and stage_platform.elapsed >= stage_platform.period
				and combat.required_enemies() == 0 and _near(prepare[1], 85.0)):
			_save_middle_checkpoint(objective)
			radio_key = "CONVOY_PREPARED"
			combat.pulse_ring(prepare[1] + Vector2(62, -37), SAFE, 37.0)
			return
	if room.has("salvage_landing") and combat.required_enemies() == 0:
		var landed: bool = objective == 3 and pilot.position.x >= room["gaps"][1].y and pilot.position.x < room["gates"][2].x
		var cleared: bool = objective == 4 and _near(room["salvage_commit"], 45.0) and pilot.position.x < room["gaps"][2].x
		if (landed or cleared) and (not middle_snapshot.get("far_bank", false) or middle_snapshot.get("step", -1) != objective):
			_save_middle_checkpoint(objective, false, true)
			radio_key = "SALVAGE_FAR_SAVED"
			combat.pulse_ring(middle_beacon.position, SAFE, 42.0)
			return
	if middle_snapshot.get("step", -1) == midpoint[0] and not middle_snapshot.get("near_bank", false):
		return
	if room.has("convoy_blocker") and _evacuated() != evacuees.size():
		return
	var at_beacon := _near(midpoint[1], 34.0)
	if room.has("tide_approach"):
		at_beacon = pilot.position.x >= room["gaps"][1].y and absf(pilot.position.y - FLOOR) < 4.0
	elif room.has("optical_switch"):
		at_beacon = (pilot.position.x >= midpoint[1].x - 35.0 and pilot.position.x < room["gaps"][0].x
			and absf(pilot.position.y - FLOOR) < 4.0)
	if objective == midpoint[0] and combat.required_enemies() == 0 and at_beacon:
		_save_middle_checkpoint()
		radio_key = "REVIEW_MIDPOINT_SAVED" if room["id"] == "03-1A" else "STAGE_CHECKPOINT_SAVED"
		combat.pulse_ring(midpoint[1] - Vector2(0, 46), SAFE, 42.0)


func _save_middle_checkpoint(step := -1, near_bank := false, far_bank := false) -> void:
	combat.recover_parts()
	if step < 0:
		step = room["midpoint"][0]
	if (middle_snapshot.get("step", -1) != step or middle_snapshot.get("near_bank", false) != near_bank
			or middle_snapshot.get("far_bank", false) != far_bank):
		pilot.buffer_charged = pilot.buffer_installed
	middle_snapshot = {"step": step, "defeated": combat.defeated_ids.duplicate(),
		"platform_cache": is_instance_valid(stage_platform) and stage_platform.cache_released}
	if near_bank:
		middle_snapshot["near_bank"] = true
	if far_bank:
		middle_snapshot["far_bank"] = true
		var point: Vector2 = room["salvage_commit"] if step == 4 else room["salvage_landing"]
		middle_beacon.position.x = point.x
	if room.has("tide_approach"):
		middle_snapshot["tide_relieved"] = tide_relieved
	if room.has("convoy_prepare"):
		middle_snapshot["convoy_repaired"] = convoy_repaired
	if room.has("optical_switch"):
		middle_snapshot["optical_suppression"] = optical_suppression
	if room.has("port_relays"):
		middle_snapshot["port_signal_cut"] = port_signal_cut
	if room["id"] == "04-4":
		middle_snapshot["message_choice"] = message_choice
	saved_weapon = weapon
	saved_scrap = scrap
	saved_loadout = loadout
	if step < room["midpoint"][0] or near_bank:
		approach_beacon.modulate = SAFE
	else:
		middle_beacon.modulate = SAFE
	Progress.store(index, weapon, scrap, loadout, -1, tuned_modules, middle_snapshot, operations)


func _tick_extension_checkpoint() -> void:
	if extension.is_empty() or objective != stations.size() or _evacuated() < evacuees.size():
		return
	if not extension_gate.disabled:
		extension_gate.set_deferred("disabled", true)
		extension_hatch.modulate = SAFE
		extension_hatch.create_tween().tween_property(extension_hatch, "position:y", -170.0, .5)
	var bank: Vector2 = extension["entry"]
	if middle_snapshot.get("extension", false) or pilot.position.x < bank.x - 30.0 or not pilot.is_on_floor():
		return
	combat.recover_parts()
	saved_weapon = weapon
	saved_scrap = scrap
	saved_loadout = loadout
	middle_snapshot = {"step": objective, "extension": true,
		"defeated": combat.defeated_ids.duplicate(), "tide_relieved": tide_relieved,
		"platform_cache": is_instance_valid(stage_platform) and stage_platform.cache_released,
		"optical_suppression": optical_suppression, "convoy_repaired": convoy_repaired,
		"port_signal_cut": port_signal_cut, "message_choice": message_choice}
	Progress.store(index, weapon, scrap, loadout, post_boss_step, tuned_modules, middle_snapshot, operations)
	extension_beacon.modulate = SAFE
	radio_key = "EXTENSION_READY"
	combat.deploy(extension["encounter"])


func _try_upgrade() -> bool:
	if machine_kind != &"":
		return false
	var bench := BENCH if _has("patrol") else ROUTE_BENCH
	if not (_has("patrol") or room.has("width")) or not _near(bench, 50.0):
		return false
	var module_bit := 1 << loadout
	if loadout == 0 and weapon == 3:
		return false
	prompt.text = "PULSE_BENCH_OPEN" if loadout == 0 else "MODULE_BENCH_OPEN"
	if Input.is_action_just_pressed("interact"):
		pulse_bench.start(weapon, scrap, 3 if weapon == 1 else 5, loadout, bool(tuned_modules & module_bit))
	return true


func _buy_upgrade(specialized: bool) -> void:
	if specialized:
		tuned_modules |= 1 << loadout
		combat.tuned_modules = tuned_modules
		radio_key = "JOURNEY_TUNING_SAVED"
		_pay_for_upgrade(Combat.TUNING_COST)
		return
	var cost := 3 if weapon == 1 else 5
	weapon += 1
	combat.weapon = weapon
	radio_key = "PULSE_UPGRADED"
	_pay_for_upgrade(cost)


func _pay_for_upgrade(cost: int) -> void:
	var bench := BENCH if _has("patrol") else ROUTE_BENCH
	scrap -= cost
	if room.has("midpoint") and middle_snapshot.get("step", -1) == room["midpoint"][0]:
		_save_middle_checkpoint(-1, middle_snapshot.get("near_bank", false), middle_snapshot.get("far_bank", false))
	else:
		saved_weapon = weapon
		saved_scrap = maxi(0, saved_scrap - cost)
		saved_loadout = loadout
		Progress.store(index, saved_weapon, saved_scrap, saved_loadout, post_boss_step, tuned_modules, middle_snapshot, operations)
	combat.burst(bench - Vector2(0, 52), SAFE, 28, 235)
	combat.pulse_ring(bench - Vector2(0, 52), SAFE, 49.0)


func _tick_interaction(delta: float) -> void:
	var tasks: Array = room["tasks"]
	prompt.text = ""
	if _victory_pending():
		prompt.text = "BOSS_VICTORY_NEXT"
		if Input.is_action_just_pressed("interact"):
			moving_room = true
			if objective < tasks.size():
				_finish_objective(tasks.back(), false)
			call_deferred("_advance")
		return
	if magnet_ready and objective == 1 and pilot.is_on_floor():
		if pilot.position.x < MAGNET_GAP.x:
			magnet_boarded = false
		elif pilot.position.x >= MAGNET_PLATFORM.x and pilot.position.x <= MAGNET_PLATFORM.y and absf(pilot.position.y - MAGNET_DECK_Y) < 4.0:
			magnet_boarded = true
	if _waiting_for_drill_start():
		var at_feeder := _near(tasks[0][0], 88.0)
		if at_feeder:
			prompt.text = tr("EARLY_DRILL_START")
			if hold > 0.0:
				prompt.text += "   %d%%" % roundi(100 * hold / .78)
		if at_feeder and Input.is_action_pressed("interact"):
			hold += delta
			if hold >= .78:
				get_meta("early_chapter")["armed"] = true
				_finish_objective(tasks[0], false)
		else:
			hold = 0.0
		return
	if machine_kind != &"" and objective < tasks.size() - 1:
		return
	if room.has("buffer_station") and not pilot.buffer_installed and _near(room["buffer_station"], 52.0):
		prompt.text = "GEAR_BUFFER_INSTALL"
		if Input.is_action_just_pressed("interact"):
			_install_buffer()
		return
	if _try_upgrade():
		return
	if room.has("port_relays") and objective == 2 and not port_signal_cut and combat.relay_target.has_area():
		if absf(pilot.position.x - combat.relay_target.get_center().x) < 540.0:
			prompt.text = "PORT_AIM_LOCK"
			return
	if room.has("optical_switch") and objective >= stage_platform.required_step and _near(room["optical_switch"], 58.0):
		prompt.text = "LIGHT_USE_BRIDGE" if optical_suppression else "LIGHT_USE_SUPPRESSION"
		if Input.is_action_just_pressed("interact"):
			_switch_optical_route()
		return
	if room.has("convoy_blocker") and stage_platform.stalled and _near(stage_platform.position, 83.0):
		prompt.text = "CONVOY_REPAIR"
		if Input.is_action_pressed("interact") and protection <= .84:
			hold += delta
			prompt.text = tr("CONVOY_REPAIR") + "   %d%%" % roundi(100.0 * hold / .70)
			if hold >= .70:
				convoy_repaired = true
				hold = 0.0
				radio_key = "CONVOY_RESUMED"
		else:
			hold = 0.0
		return
	var at_alternate := objective == 1 and room.has("alternate") and _near(room["alternate"][0])
	if objective < tasks.size() and (_near(tasks[objective][0]) or at_alternate):
		if room.has("port_relays") and objective == 2 and not port_signal_cut:
			prompt.text = "PORT_SHOOT_LOCK"
			return
		if room.has("convoy_blocker") and objective == stage_platform.required_step and stage_platform.elapsed < stage_platform.period:
			prompt.text = "CONVOY_WAIT"
			return
		if combat.required_enemies() > 0 and not _pump_cut_available():
			hold = 0.0
			prompt.text = "JOURNEY_DEFENDERS_BLOCK"
			return
		if _has("mirrors") and objective < mirror_angles.size():
			prompt.text = "JOURNEY_ROTATE"
			if Input.is_action_just_pressed("interact"):
				mirror_angles[objective] = (mirror_angles[objective] + 1) % 3
				if mirror_angles[objective] == mirror_steps[objective]:
					_finish_objective(tasks[objective], false)
			return
		if objective == _escort_step() and _evacuated() < evacuees.size():
			prompt.text = "JOURNEY_ESCORT_WAIT"
			if room.has("convoy_blocker"):
				prompt.text = tr("REVIEW_LAST_GROUP").replace("→", "←")
			return
		if _awaiting_boss():
			prompt.text = "JOURNEY_DEFEAT_CORE"
			return
		var needs_safe_landing: bool = room["id"] == "03-1A" and objective == 3 and middle_snapshot.is_empty() and not pilot.is_on_floor()
		if _striking() or protection > .84 or needs_safe_landing:
			hold = 0.0
			prompt.text = "JOURNEY_WAIT"
			return
		if objective in room.get("auto_tasks", []):
			if pilot.is_on_floor():
				_finish_objective(tasks[objective], false)
			return
		var hold_key := "JOURNEY_HOLD"
		if _pump_cut_available():
			if hold <= 0.0:
				tide_vent_on_hold = combat.required_enemies() > 0
			hold_key = "PULSE_VENT_HOLD" if tide_vent_on_hold else "PULSE_KEEP_PRESSURE"
		prompt.text = tr(hold_key)
		if hold > 0.0:
			prompt.text += "   %d%%" % roundi(100 * hold / .78)
		if _has("choice") and objective == 1:
			if Input.is_action_just_pressed("fire"):
				message_choice = not message_choice
			prompt.text += "    ·    " + tr("JOURNEY_MESSAGE_B" if message_choice else "JOURNEY_MESSAGE_A")
		if Input.is_action_pressed("interact"):
			hold += delta
			if hold >= .78:
				_finish_objective(room["alternate"] if at_alternate else tasks[objective], at_alternate)
		else:
			hold = 0.0
		return
	hold = 0.0
	var lift_exit := room.has("exit_lift")
	if _near(exit_point, 54.0 if lift_exit else 92.0):
		prompt.text = "JOURNEY_EXIT_PRESS" if objective == tasks.size() else "JOURNEY_BLOCKED"
		if lift_exit and objective == tasks.size():
			var direction := "LIFT_EXIT_ASCEND" if int(room["exit_lift"]) < 0 else "LIFT_EXIT_DESCEND"
			prompt.text = tr(direction) % tr(Route.ROOMS[index + 1]["name"])
		if _evacuated() < evacuees.size():
			prompt.text = "JOURNEY_ESCORT_WAIT"
			return
		if objective == tasks.size() and (not lift_exit or pilot.is_on_floor()) and Input.is_action_just_pressed("interact"):
			moving_room = true
			call_deferred("_advance")
	elif is_instance_valid(stage_platform) and stage_platform.powered and absf(pilot.position.x - stage_platform.launch.x) < 93.0:
		prompt.text = "STAGE_LIGHT_BRIDGE" if stage_platform.kind == &"light" else "STAGE_MOVING_DECK"
		if room["id"] == "02-1A":
			prompt.text = "TIDE_FIXED_TREAD"
		elif room["id"] == "03-1A":
			prompt.text = "PULSE_SALVAGE_CROSSING"
	elif magnet_ready and objective == 1 and pilot.position.x >= MAGNET_GAP.x - 110 and pilot.position.x < MAGNET_GAP.y:
		if magnet_boarded:
			prompt.text = "MAGNET_NEXT_JUMP"
		else:
			prompt.text = "MAGNET_FIRST_HOLD" if pilot.is_on_floor() and pilot.position.x < MAGNET_GAP.x else "MAGNET_LAND_FIRST"
	elif room["id"] == "06-1" and objective == 1 and pilot.position.x >= 585.0 and pilot.position.x < 920.0 and pilot.position.y > FLOOR - 40.0:
		prompt.text = "CROWN_GROUND_ROUTE"
	elif room.has("tide_approach") and objective == 1:
		var pump: Vector2 = tasks[1][0]
		if absf(pilot.position.x - pump.x) < 115.0 and pilot.position.y > pump.y + 45.0:
			prompt.text = "TIDE_PUMP_FROM_SIDE"


func _hit_relay() -> void:
	var at := combat.relay_target.get_center()
	relay_breaks[at] = clock
	combat.relay_target = Rect2()
	if room.has("retreat_lock"):
		_open_retreat_lock()
	elif room.has("port_relays"):
		if objective == 1:
			for enemy: Dictionary in combat.enemies:
				if enemy.get("wave", 0) == 1:
					enemy["required"] = false
					combat.power_down(enemy)
			_clear_crossfire(field_hazards[0][0])
			radio_key = "PORT_TRACKER_OFF"
		elif objective == 2:
			port_signal_cut = true
			_arm_port_relay()
			_clear_crossfire(field_hazards.back()[0])
			radio_key = "PORT_LOCK_OFF"
		_update_objective()
	else:
		_disconnect_cargo_turret()
	combat.burst(at, SAFE, 17, 130.0)


func _install_buffer() -> void:
	operations["buffer"] = true
	pilot.buffer_installed = true
	pilot.buffer_charged = true
	combat.pulse_ring(pilot.position - Vector2(0, 57), SAFE, 33.0)
	radio_key = "GEAR_BUFFER_INSTALLED"
	Progress.store(index, saved_weapon, saved_scrap, saved_loadout, post_boss_step, tuned_modules, middle_snapshot, operations)


func _disconnect_cargo_turret() -> void:
	for enemy: Dictionary in combat.enemies:
		if enemy["kind"] == &"cargo_turret":
			combat.power_down(enemy)
	radio_key = "PULSE_RELAY_OFF"


func _open_retreat_lock() -> void:
	if not is_instance_valid(retreat_lock):
		return
	retreat_lock.set_deferred("disabled", true)
	if is_instance_valid(retreat_barrier):
		retreat_barrier.set_deferred("disabled", true)
		retreat_barrier = null
		camera.limit_left = int(room_left)
	retreat_hatch.modulate = SAFE
	retreat_hatch.create_tween().tween_property(retreat_hatch, "position:y", -151.0, .53)
	radio_key = "HYDRA_RETREAT_OPEN"


func _arm_port_relay() -> void:
	if objective in [1, 2] and not port_signal_cut:
		combat.relay_target = room["port_relays"][objective - 1]
	else:
		combat.relay_target = Rect2()
		for enemy: Dictionary in combat.enemies:
			if enemy.get("wave", 0) == 2:
				enemy["required"] = true


func _switch_optical_route() -> void:
	optical_suppression = not optical_suppression
	stage_platform.powered = not optical_suppression
	if middle_snapshot.get("extension", false):
		middle_snapshot["optical_suppression"] = optical_suppression
		Progress.store(index, saved_weapon, saved_scrap, saved_loadout, post_boss_step, tuned_modules, middle_snapshot, operations)
	elif objective == room["midpoint"][0] and not middle_snapshot.is_empty() and pilot.is_on_floor() and combat.required_enemies() == 0:
		_save_middle_checkpoint()
	radio_key = "LIGHT_SUPPRESSION_ACTIVE" if optical_suppression else "LIGHT_BRIDGE_ACTIVE"


func _clear_crossfire(lane: Rect2) -> void:
	for bolt in combat.bolts.duplicate():
		if bolt.get("crossfire_lane", Rect2()) == lane:
			bolt["life"] = 0.0
			combat.bolts.erase(bolt)


func _tick_convoy() -> void:
	if not room.has("convoy_blocker") or not stage_platform.powered:
		return
	var was_stalled := stage_platform.stalled
	stage_platform.stalled = (objective == stage_platform.required_step and not convoy_repaired and stage_platform.elapsed < stage_platform.period
		and stage_platform.elapsed >= 1.15 and combat.enemies.any(combat.is_convoy_blocker))
	if was_stalled != stage_platform.stalled:
		radio_key = "CONVOY_BLOCKED" if stage_platform.stalled else "CONVOY_RESUMED"


func _deploy_wave(step: int) -> void:
	if EarlyChapter.deploy_wave(self, step):
		return
	for wave: Array in Route.WAVES.get(room["id"], []):
		if step == wave[0]:
			combat.deploy(wave[2], wave[1], step)


func _finish_objective(task: Array, used_alternate: bool) -> void:
	# Save the cleared approach before the objective advances and deploys a new wave.
	if room["id"] in ["03-1A", "06-5"] and objective == room["midpoint"][0] and middle_snapshot.is_empty():
		_save_middle_checkpoint()
	var station := alternate if used_alternate else stations[objective]
	if is_instance_valid(station):
		station.modulate = SAFE
		combat.burst(task[0] - Vector2(0, 30), SAFE, 26, 210)
	radio_key = "JOURNEY_EARTH_REPLY_B" if _has("choice") and objective == 1 and message_choice else task[3]
	if objective == 1 and room.has("alternate"):
		operations["corona_route"] = "uplink" if used_alternate else "perimeter"
	if _pump_cut_available():
		var cut: Array = room["pump_cut"]
		tide_relieved = tide_vent_on_hold if hold >= .78 else combat.required_enemies() > 0
		if tide_relieved:
			combat.cut_pump_power(objective, cut[1])
		radio_key = "PULSE_TIDE_VENTED" if tide_relieved else "PULSE_TIDE_POWERED"
	objective += 1
	EarlyChapter.after_objective(self)
	if is_instance_valid(stage_platform):
		stage_platform.powered = objective >= stage_platform.required_step
	if is_instance_valid(pressure_float):
		pressure_float.powered = objective >= pressure_float.required_step and not tide_relieved
	if cargo_relay.has_area() and objective == 1:
		combat.relay_target = cargo_relay
		radio_key = "PULSE_CARGO_LINK"
	hold = 0.0
	var gates: Array = room.get("gates", [])
	for gate_index in gates.size():
		if objective == gates[gate_index].y and gate_index != room.get("victory_gate", -1):
			_open_section_gate(gate_index)
	var module := Route.MODULE_ROOMS.find(room["id"]) + 1
	if objective == 1 and module > unlocked_modules:
		unlocked_modules = module
		module_notice = 5.4
	if room["id"] in ["06-2", "06-3A"] and objective == 3:
		_save_middle_checkpoint()
	if room.has("tide_approach") and objective == room["tide_approach"][0]:
		_save_middle_checkpoint(objective)
		radio_key = "TIDE_APPROACH_READY"
	if room.get("prototype_checkpoint", false) and objective == room["midpoint"][0]:
		_save_middle_checkpoint()
	if room.has("shelter_prepare") and objective == room["shelter_prepare"][0]:
		_save_middle_checkpoint(objective, true)
	_deploy_wave(objective)
	if room.has("port_relays"):
		_arm_port_relay()
	if room.has("optical_switch") and objective == stage_platform.required_step:
		radio_key = "LIGHT_ROUTE_READY"
	if _has("magnet") and objective == 1:
		var move_cargo := magnet_cargo.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		move_cargo.tween_property(magnet_cargo, "position", MAGNET_CARGO_POSITION, .44)
		move_cargo.tween_callback(_set_magnet_deck)
	if _has("valves") and objective == 3:
		for enemy in combat.enemies.duplicate():
			if enemy.get("turret", false):
				combat.burst(enemy["pos"], SAFE, 25, 210)
				combat.enemies.erase(enemy)
	if objective == _escort_step():
		if _has("escape"):
			escape_timer = 38.0
		if room.has("evacuation"):
			var plan: Array = room["evacuation"]
			_start_evacuation(plan[1], plan[2], plan[3], plan[4])
		else:
			_start_evacuation(1, "CHR_LAN", 408.0, 1075.0)
	if _has("rescue") and objective == stations.size():
		var rescue: Array = room["rescue"]
		_start_evacuation(rescue[0], "CHR_MINER", rescue[1], rescue[2])
	if objective == stations.size():
		escape_timer = -1.0
		if room["id"] == "06-3A":
			combat.disperse()
		if _evacuated() == evacuees.size():
			door.modulate = SAFE
		if machine_kind == &"" and is_instance_valid(landmark) and _has("strike"):
			landmark.modulate = Color("#6f8290")
			var center := landmark.position + Vector2(12, -22)
			combat.burst(center, ALERT, 45, 245)
			sound.play_explosion(center, false)
		if room["landmark"] == "BOSS_DREDGER":
			_prop("IT_FUEL", exit_point - Vector2(111, 0), Vector2(70, 76))
	_update_objective()


func _set_magnet_deck() -> void:
	_deck(MAGNET_PLATFORM.x, MAGNET_PLATFORM.y, MAGNET_DECK_Y, true)
	magnet_ready = true


func _open_section_gate(gate_index: int) -> void:
	section_gates[gate_index].set_deferred("disabled", true)
	var hatch := section_gate_art[gate_index]
	hatch.modulate = SAFE
	combat.burst(hatch.position, SAFE, 16, 142)
	hatch.create_tween().tween_property(hatch, "position:y", -170.0, .5)


func _update_objective() -> void:
	var tasks: Array = room["tasks"]
	if cargo_relay.has_area() and combat.relay_target.has_area() and not combat.enemies.any(func(enemy: Dictionary) -> bool:
		return enemy["kind"] == &"cargo_turret" and not enemy.get("offline", false)):
		combat.relay_target = Rect2()
	advice.text = tasks[objective][1] if objective < tasks.size() else "JOURNEY_NEXT"
	var defenders := combat.required_enemies()
	if room["id"] == "04-2" and objective == 3 and defenders == 0 and not archive_access_announced:
		archive_access_announced = true
		radio_key = "EXP_RADIO_PRISM"
	if room.has("port_relays") and objective == 1 and defenders == 0:
		combat.relay_target = Rect2()
	if _victory_pending():
		advice.text = "BOSS_VICTORY_NEXT"
	elif _waiting_for_drill_start():
		advice.text = "DRILL_LOCATE_FEEDER"
	elif _pump_cut_available():
		advice.text = "REVIEW_PUMP_CHOICE"
	elif room.has("port_relays") and objective == 1 and defenders > 0:
		advice.text = "PORT_OUTER"
	elif room.has("port_relays") and objective == 2 and not port_signal_cut:
		advice.text = "PORT_SHOOT_LOCK"
	elif defenders > 0 and not (room["id"] == "04-2" and objective < mirror_angles.size()):
		advice.text = tr("JOURNEY_DEFENDERS_LEFT") % defenders
	elif _approaching_boss():
		advice.text = "JOURNEY_ARENA_ENTER"
	elif _awaiting_boss():
		advice.text = "JOURNEY_DEFEAT_CORE"
	elif machine_kind != &"" and objective == tasks.size() - 1:
		advice.text = tasks[objective][1] if room.has("victory_gate") else "JOURNEY_BOSS_FINISH_CONTROL"
	elif objective == 1 and room.has("alternate"):
		advice.text = "JOURNEY_ROUTE_CHOICE"
	elif objective in [_escort_step(), tasks.size()] and _evacuated() < evacuees.size():
		advice.text = "JOURNEY_ESCORT_WAIT"
	elif room["id"] == "06-5" and objective == _escort_step():
		advice.text = "EVAC_SHUTTLE_READY"


func _awaiting_boss() -> bool:
	return boss_health > 0 and objective == stations.size() - 1


func _victory_pending() -> bool:
	return post_boss_step >= 0 and boss_health == 0


func _waiting_for_drill_start() -> bool:
	return room.get("manual_start", false) and boss_health > 0 and not get_meta("early_chapter", {}).get("armed", false)


func _approaching_boss() -> bool:
	return boss_health > 0 and objective < stations.size() - 1


func _boss_fighting() -> bool:
	return _in_arena() or _sweep_engaged()


func _tick_tracking_strike(delta: float) -> void:
	if machine_kind == &"serpent" and colossus_clock < Colossus.PERIOD * 3:
		return
	if strike_time >= 0.0:
		var next := strike_time + delta
		if strike_time < TRACK_WARNING and next >= TRACK_WARNING:
			var ground := Vector2(strike_zone.get_center().x, FLOOR - 9)
			sound.play_drill_attack(ground, &"column")
			combat.burst(ground, TRACK_COLOR, 27, 244)
			combat.pulse_ring(ground, TRACK_COLOR, 69)
		if next >= TRACK_WARNING and next < TRACK_END and strike_zone.intersects(pilot.hurt_box()):
			_damage(2, &"arc")
		strike_time = next if next < TRACK_END else -1.0
		return
	if absf(pilot.position.x - watch_x) > 74.0:
		watch_x = pilot.position.x
		watch_time = 0.0
	watch_time += delta
	if watch_time >= TRACK_DELAY and _tracking_window_open():
		var x := clampf(pilot.position.x, room_left + 60, battle_right - 60)
		strike_zone = Rect2(x - 59, FLOOR - 400, 118, 400)
		strike_time = 0.0
		watch_time = 0.0
		sound.play_drill_attack(strike_zone.get_center(), &"windup")


func _tracking_window_open() -> bool:
	if _sweep_engaged():
		if _sweep_phase() >= SWEEP_WARNING and _sweep_phase() < SWEEP_STOP:
			return false
	elif _in_arena():
		var phase := _arena_phase()
		var window := _arena_window(phase)
		if machine_kind == &"archive" and objective > 0:
			window = Vector3(Archive.FIRST_WINDOW.x, Archive.FIRST_WINDOW.y, Archive.SECOND_WINDOW.z)
		if machine_kind == &"serpent" and colossus_clock >= Colossus.PERIOD * 3 and Colossus.move(machine_kind, colossus_clock) == &"laser":
			window.z = SERPENT_BACKWASH + .06
		if _serpent_second_geyser():
			window.z = SERPENT_SECOND_END
		if phase >= window.x and phase < window.z:
			return false
	else:
		return false

	# A projectile can remain dangerous after its launch window closes.
	return not combat.bolts.any(func(bolt: Dictionary) -> bool:
		return bolt.get("arena_projectile", false) or bolt.get("archive_prism", false) or bolt.get("hydra_shell", false))


func _damage(amount: int, cue: StringName) -> void:
	if protection > 0.0 or health <= 0:
		return
	if pilot.buffer_charged and amount > 0:
		pilot.buffer_charged = false
		amount -= 1
		radio_key = "GEAR_BUFFER_HIT"
		combat.pulse_ring(pilot.position - Vector2(0, 52), Color("#abdefa"), 46.0)
	health = maxi(0, health - amount)
	protection = 1.15
	hold = 0.0
	if cue != &"":
		sound.play_trap(cue)


func _recover() -> void:
	weapon = saved_weapon
	scrap = saved_scrap
	if room["id"] != "03-2" or middle_snapshot.get("step", -1) != 1:
		loadout = saved_loadout
	if room.has("alternate") and middle_snapshot.is_empty():
		operations.erase("corona_route")
	_load_room(index, post_boss_step, middle_snapshot)
	if post_boss_step < 0 and middle_snapshot.is_empty():
		radio_key = "JOURNEY_RESTORE"
	moving_room = false


func _sector() -> float:
	return fposmod(clock, 4.5)


func _arena_phase() -> float:
	if machine_kind == &"hydra" or Colossus.available(machine_kind):
		return fposmod(colossus_clock, Colossus.PERIOD)
	return fposmod(colossus_clock, Archive.PERIOD) if machine_kind == &"archive" else _sector()


func _arena_warning() -> float:
	return _arena_window(_arena_phase()).x


func _arena_window(phase: float) -> Vector3:
	if machine_kind == &"archive":
		return Archive.window(phase, objective > 0)
	if machine_kind == &"hydra":
		if _hydra_attack() == HydraAttack.RUSH:
			return HYDRA_RUSH
		return HYDRA_REPEATED_FAN if _hydra_attack() == HydraAttack.FAN and _boss_half_health() else HYDRA_VOLLEY
	if Colossus.available(machine_kind):
		var attack := Colossus.move(machine_kind, colossus_clock)
		if _serpent_second_geyser():
			return Vector3(ARENA_WARNING, ARENA_START, 2.85)
		if attack == &"rift":
			return Vector3(ARENA_WARNING, ARENA_START, ARENA_START + Colossus.RIFT_DURATION)
		if attack == &"mortar":
			return Vector3(ARENA_WARNING, ARENA_START, TWIN_VOLLEY_STOP)
	return Vector3(ARENA_WARNING, ARENA_START, ARENA_STOP)


func _in_arena() -> bool:
	return (_has("strike") and objective < stations.size() and (machine_kind == &"" or boss_health > 0)
		and (colossus_clock > 0.0 or (pilot.position.x >= ARENA_ENTRY and (machine_kind == &"" or boss_entry >= BOSS_ENTRY_TIME))))


func _striking() -> bool:
	if not _in_arena():
		return false
	var phase := _arena_phase()
	var window := _arena_window(phase)
	if machine_kind == &"command" and Colossus.move(machine_kind, colossus_clock) == &"rift":
		var elapsed := phase - window.y
		if elapsed >= Colossus.RIFT_PAUSE.x and elapsed < Colossus.RIFT_PAUSE.y:
			return false
	return phase >= window.y and phase < window.z


func _play_arena_attack(zone: Rect2) -> void:
	var center := zone.get_center()
	if machine_kind == &"archive":
		var attack := _archive_attack()
		if attack in [Archive.Attack.HIGH, Archive.Attack.LOW, Archive.Attack.LOCKDOWN]:
			sound.play_laser(center)
		else:
			sound.play_drill_attack(center, &"ram" if attack == Archive.Attack.WAVE else &"column")
	elif Colossus.available(machine_kind):
		var attack := Colossus.move(machine_kind, colossus_clock)
		if attack in [&"fire", &"embers"]:
			sound.play_trap(&"flame")
		elif attack in [&"mortar", &"ram"]:
			sound.play_cannon(center)
		else:
			sound.play_drill_attack(center, &"ram" if attack in [&"wave", &"shards"] else &"column")
	else:
		sound.play_drill_attack(center, &"column")


func _jet_rect() -> Rect2:
	return Rect2(557, FLOOR - HazardArt.JET_HEIGHT, 55, HazardArt.JET_HEIGHT)


func _jet_live(phase: float) -> bool:
	return phase >= JET_START and phase < JET_STOP


func _arc_rect() -> Rect2:
	return Rect2(543, 511, 177, 23)


func _arena_color() -> Color:
	if machine_kind == &"archive":
		return Archive.COLORS[_archive_attack()]
	if Colossus.available(machine_kind):
		return Colossus.COLORS[Colossus.move(machine_kind, colossus_clock)]
	return Color("#c99bff") if room["id"] in ["04-3", "06-3"] else ALERT


func _arena_zones() -> Array[Rect2]:
	if machine_kind == &"archive":
		return Archive.lanes(_archive_attack(), FLOOR, battle_right, strike_x, _arena_phase())
	if Colossus.available(machine_kind):
		var attack := Colossus.move(machine_kind, colossus_clock)
		var foot := _boss_foot()
		foot.y = FLOOR
		if machine_kind == &"skull" and objective > 0 and attack == &"embers":
			var pillars: Array[Rect2] = []
			var center := clampf(strike_x, 340, battle_right - 340)
			var count := 5 if _boss_half_health() else 4
			for i in count:
				pillars.append(Rect2(center + (i - 2) * 132 - 34, FLOOR - 138, 68, 138))
			return pillars
		var phase := _arena_phase()
		var window := _arena_window(phase)
		var travel := clampf(inverse_lerp(window.y, window.z, phase), 0.0, 1.0)
		var side := Colossus.side_for(strike_x, foot.x)
		var lanes := Colossus.lanes(attack, foot, strike_x, side, battle_right, travel)
		if machine_kind == &"twins":
			if attack == &"ram" and twin_arm_health[int(side > 0)] == 0:
				return []
			if attack == &"pincer":
				for arm in [1, 0]:
					if twin_arm_health[arm] == 0:
						lanes.remove_at(arm)
		return lanes
	return []


func _colossus_fires_shells() -> bool:
	return Colossus.available(machine_kind) and Colossus.move(machine_kind, colossus_clock) in [&"undertow", &"mortar", &"railfan"]


func _serpent_second_geyser() -> bool:
	return machine_kind == &"serpent" and boss_health > 0 and _boss_half_health() and Colossus.move(machine_kind, colossus_clock) == &"geyser"


func _serpent_second_zones() -> Array[Rect2]:
	var center := clampf(strike_x, 170.0, battle_right - 170.0)
	return [Rect2(center - 110, FLOOR - 300, 60, 300), Rect2(center + 50, FLOOR - 300, 60, 300)]


func _fire_colossus_shells(second := false) -> void:
	var foot := _boss_foot()
	var attack := Colossus.move(machine_kind, colossus_clock)
	if attack == &"railfan":
		for arm in range(2):
			var muzzle := Colossus.twin_launcher(foot, arm)
			var heading := muzzle.direction_to(Vector2(strike_x, FLOOR - (32 if arm == 0 else 128)))
			for angle in [-.17, 0.0, .17]:
				var beam := _arena_shell(muzzle, heading.rotated(angle) * 940.0, 0.0, Colossus.COLORS[attack])
				beam["pressure_shell"] = true
			combat.pulse_ring(muzzle, Colossus.COLORS[attack], 54)
			sound.play_cannon(muzzle)
	elif attack == &"undertow":
		var side := Colossus.side_for(strike_x, foot.x)
		var muzzle := foot + Vector2(side * 194.0, -45)
		for velocity: Vector2 in [Vector2(500, -104), Vector2(645, -155), Vector2(770, -190)]:
			var shell := _arena_shell(muzzle, velocity * Vector2(side, 1), 700.0, Colossus.COLORS[attack])
			shell["pressure_shell"] = true
		sound.play_cannon(muzzle)
	else:
		var zones := _arena_zones()
		if second:
			zones = Colossus.mortar_followup(zones)
		var shell_tint: Color = Color("#a4ddff") if second else Colossus.COLORS[attack]
		for i in zones.size():
			var muzzle := Colossus.twin_launcher(foot, 1 - i)
			var target := Vector2(zones[i].get_center().x, FLOOR)
			var seconds := .52 if i == 0 else .61
			var gravity := 2300.0
			var velocity := (target - muzzle) / seconds - Vector2(0, gravity * (seconds - 1.0 / 60) * .5)
			var shell := _arena_shell(muzzle, velocity, gravity, shell_tint)
			shell["impact_radius"] = zones[i].size.x * .5
		sound.play_cannon(foot - Vector2(0, 216))


func _tick_colossus_followup(previous: float, phase: float) -> void:
	if not Colossus.available(machine_kind):
		return
	var attack := Colossus.move(machine_kind, colossus_clock)
	if attack == &"mortar" and previous < TWIN_SECOND_VOLLEY and phase >= TWIN_SECOND_VOLLEY:
		_fire_colossus_shells(true)
	if _serpent_second_geyser() and previous < SERPENT_SECOND_START and phase >= SERPENT_SECOND_START:
		for zone in _serpent_second_zones():
			_play_arena_attack(zone)
			combat.pulse_ring(Vector2(zone.get_center().x, FLOOR - 10), Color("#61ead4"), 66)
	if machine_kind == &"serpent" and colossus_clock >= Colossus.PERIOD * 3 and attack == &"laser" and previous < SERPENT_BACKWASH and phase >= SERPENT_BACKWASH:
		var foot := _boss_foot()
		var side := Colossus.side_for(strike_x, foot.x)
		var muzzle := foot + Vector2(side * 194, -24)
		var wave := _arena_shell(muzzle, Vector2(side * 1100, 0), 0.0, Color("#61ead4"))
		wave["tidal_wave"] = true
		sound.play_cannon(muzzle)
	var reopen := ARENA_START + Colossus.RIFT_PAUSE.y
	if attack == &"rift" and previous < reopen and phase >= reopen:
		sound.play_drill_attack(_boss_foot() - Vector2(0, 107), &"column")


func _arena_shell(at: Vector2, velocity: Vector2, gravity: float, tint: Color) -> Dictionary:
	combat._spawn_bolt(at, velocity, false, 2, &"", true, false)
	var shell: Dictionary = combat.bolts.back()
	shell["arena_projectile"] = true
	shell["gravity"] = gravity
	shell["tint"] = tint
	combat.burst(at, tint, 10, 180.0)
	return shell


func _boss_target() -> Rect2:
	if boss_health == 0:
		return Rect2()
	var x := landmark.position.x
	var foot := landmark.position - BossArt.hull_rect(machine_kind).get_center()
	match machine_kind:
		&"drill":
			var side := 1.0 if landmark.flip_h else -1.0
			return Rect2(x - 96 - side * 45, FLOOR - 158, 192, 149)
		&"serpent":
			return Rect2(x - (107 if landmark.flip_h else 158), FLOOR - 170, 265, 156)
		&"twins":
			return Rect2(x - 142, FLOOR - 276, 284, 254)
		&"archive":
			return Rect2(x - 76, foot.y - 216, 152, 170)
		&"skull":
			return Rect2(x - 129, FLOOR - 337, 258, 321)
		&"command":
			return Rect2(x - 115, FLOOR - 225, 230, 213)
		&"hydra":
			return Rect2(x - 155, FLOOR - 173, 310, 162)
	return Rect2()


func _twin_arm_rect(arm: int) -> Rect2:
	var shoulder := _boss_foot() + Vector2(-215.0 if arm == 0 else 215.0, -155.0)
	return Rect2(shoulder - Vector2(41, 64), Vector2(82, 133))


func _hit_twin_arm(arm: int, at: Vector2, power: int) -> void:
	if machine_kind != &"twins" or not _in_arena() or twin_arm_health[arm] <= 0:
		return
	twin_arm_health[arm] = maxi(0, twin_arm_health[arm] - power)
	combat.burst(at, Color("#9ccee3"), 10, 156)
	combat.pulse_ring(at, Color("#9ccee3"), 24)
	if twin_arm_health[arm] > 0:
		return
	combat.arena_parts[arm] = Rect2()
	var limb := twin_arms[arm]
	limb.reparent(world)
	limb.show_behind_parent = false
	var side := -1.0 if arm == 0 else 1.0
	var fall := limb.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(limb, "position", limb.position + Vector2(side * 79.0, 79.0), .48).set_ease(Tween.EASE_IN)
	fall.tween_property(limb, "modulate", Color("#596674"), .47)
	combat.burst(at, ALERT, 40, 245)
	combat.shake = maxf(combat.shake, 4.0)
	sound.play_explosion(at, false)
	radio_key = "TWIN_ARM_LEFT_OFF" if arm == 0 else "TWIN_ARM_RIGHT_OFF"


func _hit_arena_boss(at: Vector2, power: int) -> void:
	if boss_health <= 0 or not _boss_fighting():
		return
	if CORE_WINDOWS.has(machine_kind) and not _core_open():
		var armor := Color("#c99bff") if machine_kind == &"archive" else ALERT
		combat.burst(at, armor, 8, 136)
		combat.pulse_ring(at, armor, 32.0)
		return
	if machine_kind == &"drill" and _sweep_engaged() and _sweep_phase() < SWEEP_STOP:
		power = maxi(1, floori(power * .33))
	var old_health := boss_health
	boss_health -= power
	boss_flash = .12
	combat.burst(at, SAFE, 13, 185)
	if boss_health <= 0:
		_disable_arena_boss()
	elif old_health * 2 > BOSS_HEALTH[machine_kind] and _boss_half_health():
		combat.shake = 5.0
		combat.pulse_ring(landmark.position, tint.lightened(.48), 145.0)
		combat.burst(landmark.position, SAFE, 27, 225)
		sound.play_drill_attack(landmark.position, &"windup")
	else:
		combat.pulse_ring(at, SAFE, 24.0)


func _disable_arena_boss() -> void:
	if not combat.arena_target.has_area():
		return
	boss_health = 0
	strike_time = -1.0
	boss_flash = 0.0
	combat.arena_target = Rect2()
	combat.arena_parts.clear()
	for arm in twin_arms.size():
		if twin_arm_health[arm] > 0:
			twin_arms[arm].hide()
			twin_arm_health[arm] = 0
	landmark.modulate = Color("#6f8290")
	var center := _boss_foot() - Vector2(0, 103)
	combat.burst(center, ALERT, 46, 260)
	combat.pulse_ring(center, ALERT.lightened(.28), 180.0)
	combat.shake = 6.0
	sound.play_explosion(center, true)
	for bolt in combat.bolts.duplicate():
		if bolt.get("arena_projectile", false) or bolt.get("archive_prism", false) or bolt.get("hydra_shell", false) or (room["id"] in ["01-4", "02-4"] and not bolt["friendly"]):
			combat.bolts.erase(bolt)
	combat.recover_parts()
	post_boss_step = objective
	if room.has("victory_gate"):
		_open_section_gate(room["victory_gate"])
	saved_weapon = weapon
	saved_scrap = scrap
	saved_loadout = loadout
	Progress.store(index, weapon, scrap, loadout, post_boss_step, tuned_modules, middle_snapshot, operations)
	radio_key = room["tasks"].back()[3]
	_update_objective()


func _boss_foot() -> Vector2:
	return landmark.position - BossArt.hull_rect(machine_kind).get_center()


func _tick_boss_entry(delta: float) -> void:
	if boss_entry == 0.0 and pilot.position.x < SWEEP_ENTRY_TRIGGER:
		return
	boss_entry = minf(BOSS_ENTRY_TIME, boss_entry + delta)
	landmark.position.x = lerpf(BOSS_ENTRY_X, landmark_home.x, smoothstep(0.0, BOSS_ENTRY_TIME, boss_entry))


func _tick_arena_movement(delta: float) -> void:
	boss_motion = 0.0
	var phase := _arena_phase()
	var period := Archive.PERIOD if machine_kind == &"archive" else Colossus.PERIOD
	var end := Archive.SECOND_WINDOW.z if machine_kind == &"archive" and objective > 0 else _arena_window(phase).z
	if not _in_arena() or (phase >= _arena_warning() and phase < end):
		return
	var cycle := floori(colossus_clock / period)
	var direction := -1.0 if cycle % 2 == 0 else 1.0
	var middle := clampf(pilot.position.x, 925.0, battle_right - 750.0)
	var target := middle + direction * 245.0
	var speed := 290.0 if _boss_half_health() else 240.0
	var previous := landmark.position.x
	landmark.position.x = move_toward(previous, target, delta * speed)
	boss_motion = signf(landmark.position.x - previous)


func _hydra_attack() -> Colossus.HydraAttack:
	return (floori(colossus_clock / Colossus.PERIOD) % HydraAttack.size()) as Colossus.HydraAttack


func _tick_hydra(previous_phase: float, delta: float) -> void:
	boss_motion = 0.0
	if not _in_arena():
		return
	if is_instance_valid(retreat_barrier):
		retreat_barrier.set_deferred("disabled", true)
		retreat_barrier = null
		camera.limit_left = int(room_left)
	var phase := _arena_phase()
	var window := _arena_window(phase)
	var rushing := _hydra_attack() == HydraAttack.RUSH
	var previous_x := landmark.position.x
	if phase < window.x:
		if absf(pilot.position.x - previous_x) > 65.0:
			hydra_side = Colossus.side_for(pilot.position.x, previous_x)
		var target := pilot.position.x - hydra_side * 472.0
		landmark.position.x = move_toward(previous_x, clampf(target, room_left + 380.0, room_width - 380.0), delta * 280.0)
	elif rushing and _striking():
		landmark.position.x = clampf(previous_x + hydra_side * 485.0 * delta, room_left + 380.0, room_width - 380.0)
	boss_motion = signf(landmark.position.x - previous_x)
	if previous_phase < window.x and phase >= window.x:
		sound.play_drill_attack(landmark.position, &"windup")
	if previous_phase < window.y and phase >= window.y:
		if rushing:
			sound.play_drill_attack(_boss_foot(), &"ram")
		else:
			_fire_hydra_salvo()
	if window == HYDRA_REPEATED_FAN and previous_phase < HYDRA_SECOND_FAN and phase >= HYDRA_SECOND_FAN:
		_fire_hydra_salvo(true)


func _fire_hydra_salvo(second := false) -> void:
	var attack := _hydra_attack()
	var foot := _boss_foot()
	for head in Colossus.HYDRA_HEADS.size():
		var muzzle := Colossus.hydra_muzzle(foot, head, attack, hydra_side)
		var direction := Colossus.hydra_direction(attack, head, hydra_side)
		var tint := Colossus.hydra_tint(attack, head, hydra_side)
		if second:
			tint = tint.lerp(Color("#efdfff"), .58)
		combat._spawn_bolt(muzzle, direction * HYDRA_SHELL_SPEED, false, 1, &"", true, false)
		var shell: Dictionary = combat.bolts.back()
		shell["hydra_shell"] = true
		shell["tint"] = tint
		combat.burst(muzzle, tint, 9, 238.0)
	sound.play_cannon(foot - Vector2(0, 126))


func _hydra_ram() -> Rect2:
	var front := _boss_foot() + Vector2(hydra_side * 218, -49)
	return Rect2(front - Vector2(61, 0), Vector2(122, 49))


func _archive_attack() -> Archive.Attack:
	return Archive.attack(colossus_clock, objective > 0)


func _archive_emitter() -> Vector2:
	return Vector2(landmark.position.x, FLOOR - 155)


func _fire_archive_prism() -> void:
	var origin := _archive_emitter()
	var rays := Archive.prism_vectors(origin, strike_x)
	for i in rays.size():
		combat._spawn_bolt(origin, rays[i] * Archive.PRISM_SPEED, false, 1, &"", false, i == 0)
		var bolt: Dictionary = combat.bolts.back()
		bolt["archive_prism"] = true
		bolt["tint"] = Archive.COLORS[Archive.Attack.PRISM]
		bolt["life"] = Archive.PRISM_RANGE / Archive.PRISM_SPEED
		if i == 1:
			bolt["reflections"] = 1


func _boss_half_health() -> bool:
	return boss_health * 2 <= BOSS_HEALTH[machine_kind]


func _core_open() -> bool:
	var window: Vector2 = CORE_WINDOWS[machine_kind]
	var phase := _arena_phase()
	if machine_kind == &"command" and Colossus.move(machine_kind, colossus_clock) == &"rift":
		window.x = _arena_window(phase).z
	return objective > 0 and _boss_fighting() and boss_health > 0 and (phase >= window.x or phase < window.y)


func _sweep_engaged() -> bool:
	return machine_kind == &"drill" and boss_health > 0 and sweep_clock > 0.0


func _sweep_phase() -> float:
	return fposmod(sweep_clock, SWEEP_PERIOD)


func _sweep_attack() -> DrillAttack:
	return (floori(sweep_clock / SWEEP_PERIOD) % DrillAttack.size()) as DrillAttack


func _sweep_direction() -> float:
	return -1.0 if _sweep_attack() == DrillAttack.CHARGE else 1.0


func _tick_drill(delta: float) -> void:
	if _waiting_for_drill_start():
		return
	if _sweep_engaged() or (sweep_entry >= SWEEP_ENTRY_TIME and pilot.position.x >= ARENA_ENTRY):
		_tick_sweep(delta)
	elif sweep_entry < SWEEP_ENTRY_TIME and (sweep_entry > 0.0 or pilot.position.x >= SWEEP_ENTRY_TRIGGER):
		sweep_entry = minf(SWEEP_ENTRY_TIME, sweep_entry + delta)
		landmark.position.x = lerpf(SWEEP_ENTRY_X, SWEEP_LIMITS.y, smoothstep(0.0, SWEEP_ENTRY_TIME, sweep_entry))


func _tick_sweep(delta: float) -> void:
	var previous := _sweep_phase()
	sweep_clock += delta
	var phase := _sweep_phase()
	var attack := _sweep_attack()
	if attack in [DrillAttack.CHARGE, DrillAttack.OVERDRIVE]:
		var direction := _sweep_direction()
		var stop := SWEEP_STOP if attack == DrillAttack.CHARGE else SWEEP_OVERDRIVE_STOP
		var travel := smoothstep(SWEEP_START, stop, phase)
		landmark.position.x = lerpf(SWEEP_LIMITS.x, SWEEP_LIMITS.y, travel if direction > 0.0 else 1.0 - travel)
		landmark.flip_h = direction > 0.0
	elif phase < SWEEP_WARNING:
		strike_x = pilot.position.x
		landmark.flip_h = strike_x > landmark.position.x
	if previous < SWEEP_WARNING and phase >= SWEEP_WARNING:
		sound.play_drill_attack(_boss_foot() - Vector2(0, 68), &"windup")
	match attack:
		DrillAttack.CHARGE:
			if previous < SWEEP_START and phase >= SWEEP_START:
				sound.play_drill_attack(_boss_foot() - Vector2(0, 38), &"ram")
			if previous < SWEEP_STOP and phase >= SWEEP_STOP:
				var muzzle := _boss_foot() - Vector2(_sweep_direction() * 115, 19)
				_fire_drill_cutter(muzzle, -_sweep_direction() * 560.0, Color("#e7ba71"))
		DrillAttack.CUTTERS:
			for shot in range(2):
				var trigger := SWEEP_START + .30 * shot
				if previous < trigger and phase >= trigger:
					var side := 1.0 if landmark.flip_h else -1.0
					var muzzle := _boss_foot() + Vector2(side * 191, -73 - shot * 8)
					_fire_drill_cutter(muzzle, side * 670.0, Color("#8bd8ff"))
		DrillAttack.VENTS:
			for vent in range(3):
				var trigger := SWEEP_START + SWEEP_VENT_SPACING * vent
				if previous < trigger and phase >= trigger:
					var at := Vector2(_sweep_vent(vent).get_center().x, FLOOR - 14)
					combat.burst(at, ALERT, 25, 258)
					sound.play_drill_attack(at, &"column")
		DrillAttack.OVERDRIVE:
			for wave in range(3):
				var trigger := SWEEP_START + .26 * wave
				if previous < trigger and phase >= trigger:
					var muzzle := _boss_foot() + Vector2(181, -18)
					var shock := _arena_shell(muzzle, Vector2(1350, 0), 0.0, Color("#84eaff"))
					shock["ground_shock"] = true
					sound.play_drill_attack(muzzle, &"ram")


func _fire_drill_cutter(muzzle: Vector2, speed: float, tint: Color) -> void:
	var disc := _arena_shell(muzzle, Vector2(speed, 0), 0.0, tint)
	disc["disc"] = true
	disc["life"] = 1.73
	sound.play_cannon(muzzle)


func _sweep_vent(index: int) -> Rect2:
	var side := 1.0 if landmark.flip_h else -1.0
	var center := clampf(strike_x, 270, battle_right - 270) + side * (index - 1) * 184
	return Rect2(center - 33, FLOOR - HazardArt.JET_HEIGHT, 66, HazardArt.JET_HEIGHT)


func _sweep_rect() -> Rect2:
	return Rect2(landmark.position.x - 98 + _sweep_direction() * 38, FLOOR - 54, 196, 54)


func _water_jet_state(jet: int, pulse: float) -> WaterJet:
	if jet >= 0 and jet < objective:
		return WaterJet.CLOSED
	if pulse >= WATER_START and pulse < WATER_STOP:
		return WaterJet.FIRING
	if pulse >= WATER_WARNING and pulse < WATER_START:
		return WaterJet.WARNING
	return WaterJet.READY


func _field_water_state(hazard: Array, pulse: float) -> WaterJet:
	var valve := int(hazard[3]) if hazard.size() > 3 else 0
	if tide_relieved and valve == 4:
		return WaterJet.CLOSED
	return _water_jet_state(valve - 1, pulse)


func _tick_hazards(delta: float) -> void:
	var phase := _sector()
	var box := pilot.hurt_box()
	for hazard: Array in field_hazards + extension.get("hazards", []):
		if EarlyChapter.hazard_off(self, hazard):
			continue
		var zone: Rect2 = hazard[0]
		var kind: StringName = hazard[1]
		if _route_stops_hazard(kind):
			continue
		var stamp := clock + float(hazard[2])
		if kind == &"spikes":
			if zone.grow(-4.0).intersects(box):
				_damage(1, &"spikes")
			continue
		if kind in [&"pressure", &"ceiling_pressure"]:
			if _field_water_state(hazard, fposmod(stamp, 4.5)) == WaterJet.FIRING and zone.intersects(box):
				_damage(1, &"arc")
			continue
		if kind == &"crossfire":
			if (hazard.size() > 3 and objective < int(hazard[3])) or _crossfire_suppressed(zone):
				continue
			var pulse := fposmod(stamp, CROSSFIRE_HALF_PERIOD)
			if pulse >= CROSSFIRE_FIRE and pulse - delta < CROSSFIRE_FIRE:
				var high := floori(stamp / CROSSFIRE_HALF_PERIOD) % 2 == 1
				if _route_stops_gun(high):
					continue
				var muzzle := _crossfire_muzzle(zone, high)
				var turret := combat.crossfire_turrets[muzzle]
				if turret["hp"] <= 0 or turret["stun"] > 0.0:
					continue
				var side := 1.0 if high else -1.0
				combat._spawn_bolt(muzzle, Vector2(side * CROSSFIRE_SPEED, 0), false, 1)
				var bolt: Dictionary = combat.bolts.back()
				bolt["life"] = zone.size.x / CROSSFIRE_SPEED
				bolt["tint"] = CROSSFIRE_HIGH if high else CROSSFIRE_LOW
				bolt["crossfire_lane"] = zone
			continue
		var elapsed := fposmod(stamp, FIELD_PERIOD)
		if elapsed >= FIELD_START and elapsed < FIELD_END and zone.intersects(box):
			_damage(1, &"arc" if kind == &"arc" else &"flame" if kind in [&"steam", &"ceiling_steam", &"ceiling_flame"] else &"")
	if _has("jet") and _jet_live(phase) and _jet_rect().intersects(box):
		_damage(1, &"flame")
	if _has("arc") and phase > ARC_START and phase < ARC_STOP and _arc_rect().intersects(box):
		_damage(1, &"arc")
	if _sweep_engaged():
		var attack := _sweep_attack()
		var sweep := _sweep_phase()
		if attack in [DrillAttack.CHARGE, DrillAttack.OVERDRIVE]:
			var stop := SWEEP_STOP if attack == DrillAttack.CHARGE else SWEEP_OVERDRIVE_STOP
			if sweep >= SWEEP_START and sweep < stop and _sweep_rect().intersects(box):
				_damage(2, &"spikes")
		elif attack == DrillAttack.VENTS:
			for vent in range(3):
				var elapsed := sweep - (SWEEP_START + SWEEP_VENT_SPACING * vent)
				if elapsed >= 0.0 and elapsed < SWEEP_VENT_DURATION and _sweep_vent(vent).intersects(box):
					_damage(2, &"flame")
	if _has("valves"):
		for jet in range(objective, VALVE_JETS.size()):
			var pulse := fposmod(phase + jet * 1.14, 4.5)
			if _water_jet_state(jet, pulse) == WaterJet.FIRING and VALVE_JETS[jet].intersects(box):
				_damage(1, &"arc")
	if _has("scanner") and objective == 0 and not alarm_raised and scanner_zone.intersects(box):
		alarm_raised = true
		radio_key = "JOURNEY_SCANNER_ALARM"
		combat.deploy(room.get("scanner_guards", Route.SCANNER_REINFORCEMENTS))
	if machine_kind == &"hydra":
		if _hydra_attack() == HydraAttack.RUSH and _striking() and _hydra_ram().intersects(box):
			_damage(2, &"spikes")
	elif _in_arena():
		var phase_now := _arena_phase()
		if _serpent_second_geyser() and phase_now >= SERPENT_SECOND_START and phase_now < SERPENT_SECOND_END:
			for zone in _serpent_second_zones():
				if zone.intersects(box):
					_damage(2, &"arc")
					break
		var tracking := Archive.tracks_target(phase_now, objective > 0) if machine_kind == &"archive" else phase_now < _arena_warning()
		if tracking:
			strike_x = clampf(pilot.position.x, 60.0, battle_right - 60.0)
			if machine_kind == &"serpent":
				landmark.flip_h = strike_x > landmark.position.x
		elif _striking() and not _colossus_fires_shells():
			for zone in _arena_zones():
				if zone.intersects(box):
					var attack := Colossus.move(machine_kind, colossus_clock) if Colossus.available(machine_kind) else &"laser"
					if attack == &"frost" and protection <= 0.0:
						frost_time = maxf(frost_time, 1.65)
					_damage(2, Colossus.cue(attack))
					break
	if _has("cold"):
		var near_heater := is_instance_valid(stage_platform) and stage_platform.warms(pilot.position)
		for x: float in heat_sources:
			near_heater = near_heater or absf(x - pilot.position.x) < 86
		var cooling := -3.8 if pilot.thermal_gear else -5.0
		warmth = clampf(warmth + (39.0 if near_heater else cooling) * delta, 0.0, 100.0)
		if warmth == 0.0:
			_damage(1, &"")
	if escape_timer >= 0.0:
		escape_timer = maxf(0.0, escape_timer - delta)
		if escape_timer == 0.0:
			health = 0


func _escort_step() -> int:
	if room.has("evacuation"):
		return room["evacuation"][0]
	return 1 if _has("escort") else -1


func _start_evacuation(count: int, character: String, start_x: float, goal_x: float) -> void:
	for member in count:
		evacuees.append(_prop(character, Vector2(start_x - member * 46, FLOOR), Vector2(72, 113)))
		evac_goals.append(goal_x + member * 34)


func _evacuated() -> int:
	var count := 0
	for member in evacuees.size():
		if evacuees[member].position.x >= evac_goals[member]:
			count += 1
	return count


func _tick_evacuation(delta: float) -> void:
	if evacuees.is_empty() or combat.required_enemies() > 0:
		return
	var previously_safe := _evacuated()
	for member in evacuees.size():
		var sprite := evacuees[member]
		var goal_x := evac_goals[member]
		sprite.position.x = move_toward(sprite.position.x, goal_x, delta * 203.0)
		sprite.visible = sprite.position.x < goal_x
		var jumping := 0.0
		if _has("escape") and sprite.position.x > 637.0 and sprite.position.x < 822.0:
			jumping = 56.0 * sin(inverse_lerp(637.0, 822.0, sprite.position.x) * PI)
		var bob := 1.6 * sin(clock * 14 + member * 1.6) if sprite.position.x < goal_x else 0.0
		sprite.position.y = FLOOR - sprite.texture.get_height() * sprite.scale.y * .43 - jumping + bob
	if previously_safe < evacuees.size() and _evacuated() == evacuees.size():
		if objective == stations.size():
			door.modulate = SAFE
		_update_objective()


func _advance() -> void:
	if is_instance_valid(epilogue):
		return
	if machine_kind != &"" and get_node("/root/LevelSelect").complete_boss_practice():
		moving_room = false
		return
	combat.recover_parts()
	saved_weapon = weapon
	saved_scrap = scrap
	saved_loadout = loadout
	Progress.store(index + 1, weapon, scrap, loadout, -1, tuned_modules, {}, operations)
	var destination: int = Route.ROOMS[index + 1]["chapter"]
	if destination != room["chapter"]:
		if destination == 6:
			sound.stop_music()
		flying = true
		pilot.locked = true
		flight = DEPARTURE_SCENE.instantiate()
		flight.origin_chapter = room["chapter"]
		flight.arrival_chapter = destination
		flight.arrival_title = Route.CHAPTERS[destination][0]
		flight.cargo_summary = Route.CHAPTERS[room["chapter"]][2]
		flight.completed.connect(_end_trip)
		add_child(flight)
	else:
		if room.has("exit_lift"):
			pilot.locked = true
			var travel := 104.0 * float(room["exit_lift"])
			var ride := create_tween()
			ride.tween_property(pilot, "position:x", exit_point.x, .12)
			ride.tween_property(door, "position:y", door.position.y + travel, .58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			ride.parallel().tween_property(pilot, "position:y", pilot.position.y + travel, .58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await ride.finished
		_load_room(index + 1)
		moving_room = false


func _end_trip() -> void:
	if not flying:
		return
	flying = false
	flight = null
	_load_room(index + 1)
	moving_room = false


func _start_epilogue() -> void:
	moving_room = false
	flying = false
	sound.stop_music()
	epilogue = CoastalEpilogue.new()
	epilogue.completed.connect(func() -> void:
		finished = true
		if Progress.checkpoint() != Route.ROOMS.size():
			Progress.store(Route.ROOMS.size(), weapon, scrap, loadout, -1, tuned_modules, {}, operations))
	epilogue.return_requested.connect(func() -> void: get_tree().change_scene_to_file(Progress.TITLE_SCENE))
	add_child(epilogue)


func _draw_background() -> void:
	Scenery.draw_view(world, room["chapter"], camera, Vector2(room_left, room_width), clock)
	if not extension.is_empty():
		ExpansionScenery.draw(world, room["chapter"], extension["entry"].x, room_width, clock)
	var span := room_width - room_left
	world.draw_rect(Rect2(room_left, 620, span, camera.limit_bottom - 620), Color("#111925"))
	if _has("magnet"):
		for rail in range(3):
			world.draw_line(Vector2(MAGNET_GAP.x, 459 + rail * 8), Vector2(MAGNET_GAP.y, 459 + rail * 8),
				Color(tint, .28), 2)
	for gap: Vector2 in floor_gaps:
		world.draw_rect(Rect2(gap.x, FLOOR, gap.y - gap.x, 190), Color("#0a1420"))
		for edge in [gap.x, gap.y]:
			world.draw_line(Vector2(edge, FLOOR), Vector2(edge, FLOOR + 150), tint.darkened(.50), 4)
		world.draw_line(Vector2(gap.x + 7, 652), Vector2(gap.y - 7, 652), Color(tint, .33), 2)
	for chamber: Vector2 in pilot.low_gravity_chambers:
		_draw_gravity_chamber(chamber)
	MiddleScenery.draw_background(self)


func _draw_gravity_chamber(chamber: Vector2) -> void:
	var glass := Color("#85c9ea")
	world.draw_rect(Rect2(chamber.x, 211, chamber.y - chamber.x, FLOOR - 211), Color(glass, .055))
	world.draw_line(Vector2(chamber.x, 214), Vector2(chamber.y, 214), Color(glass, .55), 4, true)
	world.draw_string(ThemeDB.fallback_font, Vector2(chamber.x + 12, 240), "0.58 G",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, glass)
	for x in [chamber.x, chamber.y]:
		world.draw_rect(Rect2(x - 5, 213, 10, FLOOR - 213), Color("#3c586c"))
		world.draw_dashed_line(Vector2(x, 246), Vector2(x, FLOOR), glass, 3.0, 21.0, true, true)
		for y in [398, 473]:
			var at := Vector2(x, y)
			world.draw_polyline(PackedVector2Array([at + Vector2(-8, 5), at, at + Vector2(8, 5)]), glass, 2.2, true)


func _draw_hazards() -> void:
	MiddleScenery.draw(self)
	var phase := _sector()
	EarlyChapter.draw(self)
	if magnet_ready and objective == 1:
		_draw_magnet_landing()
	if room.has("buffer_station"):
		var cradle: Vector2 = room["buffer_station"] - Vector2(0, 68)
		var glow := Color("#a2eaff") if not pilot.buffer_installed else Color("#4f6876")
		hazards.draw_colored_polygon(PackedVector2Array([cradle + Vector2(-9, -7), cradle + Vector2(9, -7),
			cradle + Vector2(11, 1), cradle + Vector2(0, 12), cradle + Vector2(-11, 1)]), Color("#293e51"))
		hazards.draw_line(cradle - Vector2(5, 0), cradle + Vector2(5, 0), glow, 3.5, true)
	if cargo_relay.has_area():
		var center := cargo_relay.get_center()
		var cable := PackedVector2Array([center, center - Vector2(0, 57), Vector2(room["cargo_turret"], 407)])
		var online := combat.relay_target.has_area()
		hazards.draw_polyline(cable, Color("#253845"), 6, true)
		var fading := relay_breaks.has(center) and clock - relay_breaks[center] < .65
		if online or fading:
			for segment in range(1, cable.size()):
				if online or clock - relay_breaks[center] < segment * .22:
					hazards.draw_line(cable[segment - 1], cable[segment], Color(ALERT, .72), 2.5, true)
		_draw_shot_switch(cargo_relay, online, relay_breaks.has(center))
	if room.has("retreat_lock"):
		var lock_box: Rect2 = room["retreat_lock"][0]
		var lock_x: float = room["retreat_lock"][1]
		var center := lock_box.get_center()
		var rail := PackedVector2Array([center, center - Vector2(0, 63), Vector2(lock_x, center.y - 63)])
		hazards.draw_polyline(rail, Color("#31465a"), 6, true)
		if combat.relay_target.has_area():
			hazards.draw_polyline(rail, Color(ALERT, .58), 2, true)
		_draw_shot_switch(lock_box, combat.relay_target.has_area())
	if room.has("port_relays"):
		for box: Rect2 in room["port_relays"]:
			var live := box == combat.relay_target
			var point := box.get_center()
			hazards.draw_line(point, point + Vector2(0, 57), Color("#516d79"), 6, true)
			if live:
				hazards.draw_circle(point, 23 + sin(clock * 8) * 2, Color(ALERT, .18), true)
			var broken: bool = (box == room["port_relays"][0] and objective > 1) or (box == room["port_relays"][1] and port_signal_cut)
			_draw_shot_switch(box, live, broken)
	if room.has("optical_switch") and objective >= stage_platform.required_step:
		_draw_optical_switch()
	if room.has("pump_cut") and objective >= room["pump_cut"][0]:
		var cut: Array = room["pump_cut"]
		var station: Vector2 = room["tasks"][cut[0]][0]
		var energized := _pump_cut_available() and combat.enemies.any(func(enemy: Dictionary) -> bool:
			return enemy.get("turret", false) and enemy.get("wave", 0) == cut[0])
		var cable := PackedVector2Array([Vector2(cut[1], 545), Vector2(cut[1], 574),
			Vector2(station.x, 574), station - Vector2(0, 37)])
		hazards.draw_polyline(cable, Color("#253845"), 6, true)
		if energized:
			hazards.draw_polyline(cable, Color(SAFE, .55 + .16 * sin(clock * 6)), 2, true)
			hazards.draw_circle(cable[0], 5, SAFE, true)
		_draw_pressure_gauge(station - Vector2(0, 97), not tide_relieved)
		_draw_pressure_gauge(room["pressure_float"][1] - Vector2(0, 56), not tide_relieved)
		_draw_tide_paths()
	if room.has("evacuation") and not evacuees.is_empty():
		_draw_evacuation_lamps()
	if room.has("convoy_shooting_deck") and objective == stage_platform.required_step and stage_platform.stalled:
		_draw_convoy_approach()
	for hazard: Array in field_hazards + extension.get("hazards", []):
		if EarlyChapter.hazard_off(self, hazard):
			continue
		if _route_stops_hazard(hazard[1]):
			continue
		var stamp := clock + float(hazard[2])
		if hazard[1] in [&"pressure", &"ceiling_pressure"]:
			var pulse := fposmod(stamp, 4.5)
			_draw_water_jet(hazard[0], pulse, _field_water_state(hazard, pulse), hazard[1] == &"ceiling_pressure")
		else:
			if hazard[1] == &"crossfire" and hazard.size() > 3 and objective < int(hazard[3]):
				stamp = 0.0
			_draw_field_hazard(hazard[0], hazard[1], stamp, _crossfire_suppressed(hazard[0]))
	if machine_kind != &"":
		_draw_boss_machine()
		if strike_time >= 0:
			if strike_time < TRACK_WARNING:
				if machine_kind == &"command":
					Colossus.draw_command_target(hazards, strike_zone, strike_time, TRACK_COLOR)
				else:
					HazardArt.strike_marker(hazards, strike_zone, strike_time, TRACK_COLOR)
			else:
				var center := strike_zone.get_center().x
				var top := Vector2(center, strike_zone.position.y)
				var bottom := Vector2(center, FLOOR)
				hazards.draw_line(top, bottom, Color(TRACK_COLOR, .25), 116, true)
				hazards.draw_line(top, bottom, Color(TRACK_COLOR, .76), 28, true)
				hazards.draw_line(top, bottom, Color("#fff1db"), 7, true)
		if boss_health > 0 and boss_entry > 0.0 and boss_entry < BOSS_ENTRY_TIME:
			var track := Rect2(landmark.position.x + 64.0, FLOOR - 30.0, 114.0, 30.0)
			HazardArt.dust_wave(hazards, track, clock, tint.lightened(.38), -1.0)
	if _has("jet"):
		HazardArt.flame_jet(hazards, _jet_rect(), phase, clock, JET_WARNING, JET_START, JET_STOP)
	if _has("arc"):
		HazardArt.electrodes(hazards, _arc_rect(), clock, phase > ARC_WARNING and phase <= ARC_START,
			phase > ARC_START and phase < ARC_STOP, Color("#c097ff"))
	if machine_kind == &"archive" and _in_arena():
		var phase_now := _arena_phase()
		var window := _arena_window(phase_now)
		if phase_now >= window.x and phase_now < window.z:
			Archive.draw_attack(hazards, _archive_attack(), _arena_zones(), _archive_emitter(), FLOOR, battle_right,
				strike_x, clock, phase_now >= window.y)
	if machine_kind == &"drill" and boss_health > 0:
		_draw_sweep()
	if _has("valves"):
		for jet in VALVE_JETS.size():
			var pulse := fposmod(phase + jet * 1.14, 4.5)
			_draw_water_jet(VALVE_JETS[jet], pulse, _water_jet_state(jet, pulse))
	if _has("scanner"):
		_draw_scanner()
	if _has("mirrors"):
		_draw_mirrors()
	if _has("escape") and escape_timer >= 0.0:
		var cable := PackedVector2Array([Vector2(1635, 545), Vector2(1680, 552),
			Vector2(1740, 556), Vector2(1775, 552), Vector2(1832, 545)])
		hazards.draw_polyline(cable, Color("#293943"), 5, true)
		hazards.draw_polyline(cable, Color("#9eafb7"), 2, true)
		for end: Vector2 in [cable[0], cable[-1]]:
			hazards.draw_circle(end, 6, Color("#637984"), true)
	if _has("cold"):
		for x: float in heat_sources:
			_draw_heater(x)
	if room.has("port_relays") and objective in [1, 2] and combat.relay_target.has_area():
		var signal_marker := combat.relay_target.get_center() - Vector2(0, 50)
		if objective == 2:
			hazards.draw_circle(signal_marker, 16, Color(ALERT, .23 + .10 * sin(clock * 7.0)), true)
			hazards.draw_circle(signal_marker, 6, ALERT.lightened(.32), true)
		else:
			_draw_circuit_marker(signal_marker, ALERT)
		return
	var tasks: Array = room["tasks"]
	var position: Vector2 = tasks[objective][0] if objective < tasks.size() else exit_point
	var defender := _nearest_defender()
	if defender != Vector2.INF and not _pump_cut_available():
		_marker(defender + Vector2(0, 71), ALERT)
		return
	if _awaiting_boss():
		return
	if _approaching_boss() and not _waiting_for_drill_start():
		_marker(Vector2(ARENA_ENTRY + 38, FLOOR))
		return
	if objective == 1 and room.has("alternate"):
		var upper: Vector2 = room["alternate"][0]
		_marker(upper)
		if _near(upper):
			position = upper
	_marker(position)
	if objective < tasks.size() and hold > 0.0:
		hazards.draw_line(position - Vector2(33, 112), position + Vector2(33, -112), Color("#172c39"), 5)
		hazards.draw_line(position - Vector2(33, 112), position + Vector2(-33 + 66 * hold / .78, -112), SAFE, 5)


func _nearest_defender() -> Vector2:
	var nearest := Vector2.INF
	var distance := INF
	for enemy in combat.enemies:
		if not enemy["required"]:
			continue
		var position: Vector2 = enemy["pos"]
		var separation := pilot.position.distance_squared_to(position)
		if separation < distance:
			distance = separation
			nearest = position
	return nearest


func _offscreen_direction(screen_x: float) -> float:
	if screen_x < 38.0:
		return -1.0
	return 1.0 if screen_x > 1242.0 else 0.0


func _draw_navigation() -> void:
	if flying or finished or moving_room or not is_instance_valid(world):
		return
	var defender := _nearest_defender()
	var tasks: Array = room["tasks"]
	var target: Vector2 = tasks[objective][0] if objective < tasks.size() else exit_point
	if room.has("port_relays") and objective in [1, 2] and combat.relay_target.has_area():
		target = combat.relay_target.get_center() + Vector2(0, 78)
	elif defender != Vector2.INF and not _pump_cut_available():
		target = defender + Vector2(0, 71)
	elif _awaiting_boss():
		target = combat.arena_target.get_center() + Vector2(0, 71)
	elif _approaching_boss() and not _waiting_for_drill_start():
		target = Vector2(ARENA_ENTRY + 38, FLOOR)
	var screen := world.get_global_transform_with_canvas() * (target - Vector2(0, 132))
	var side := _offscreen_direction(screen.x)
	if is_zero_approx(side):
		return
	var at := Vector2(43 if side < 0.0 else 1237, clampf(screen.y, 295.0, 516.0))
	var color := ALERT if (defender != Vector2.INF and not _pump_cut_available()) or _awaiting_boss() else SAFE
	navigation.draw_circle(at, 16, Color("#15212bf2"), true)
	navigation.draw_arc(at, 16.0, 0.0, TAU, 28, Color(color, .8), 1.5, true)
	if room.has("port_relays") and combat.relay_target.has_area():
		for offset in [-7.0, 7.0]:
			navigation.draw_line(at + Vector2(-8, offset), at + Vector2(8, offset), color, 2, true)
	navigation.draw_polyline(PackedVector2Array([at + Vector2(-4 * side, -7),
		at + Vector2(4 * side, 0), at + Vector2(-4 * side, 7)]), color, 2.8, true)


func _crossfire_muzzle(zone: Rect2, high: bool) -> Vector2:
	return Vector2(zone.position.x if high else zone.end.x, zone.end.y - (76.0 if high else 19.0))


func _route_stops_hazard(kind: StringName) -> bool:
	if not room.has("route_coverage"):
		return false
	match operations.get("corona_route", ""):
		"uplink": return kind == room["route_coverage"][0]
		"perimeter": return kind == room["route_coverage"][1]
	return false


func _route_stops_gun(high: bool) -> bool:
	if not room.has("route_coverage"):
		return false
	var route: String = operations.get("corona_route", "")
	return route == ("uplink" if high else "perimeter")


func _crossfire_suppressed(zone: Rect2) -> bool:
	if room.has("optical_switch"):
		return optical_suppression and zone == field_hazards.back()[0]
	if room.has("port_relays"):
		return ((objective > 1 or objective == 1 and not combat.relay_target.has_area()) and zone == field_hazards[0][0]
			or port_signal_cut and zone == field_hazards.back()[0])
	return false


func _draw_magnet_landing() -> void:
	var left := Vector2(MAGNET_PLATFORM.x + 5, MAGNET_DECK_Y - 2)
	var right := Vector2(MAGNET_PLATFORM.y - 5, MAGNET_DECK_Y - 2)
	hazards.draw_line(left, right, Color("#172735"), 8, true)
	hazards.draw_line(left, right, SAFE.darkened(.25) if magnet_boarded else SAFE, 4, true)
	var at := Vector2(MAGNET_GAP.y + 23, FLOOR - 58) if magnet_boarded else left.lerp(right, .28) - Vector2(0, 24)
	hazards.draw_rect(Rect2(at - Vector2(14, 11), Vector2(28, 22)), Color("#172735"))
	hazards.draw_polyline(PackedVector2Array([at + Vector2(-7, -3), at + Vector2(0, 4),
		at + Vector2(7, -3)]), SAFE, 3, true)


func _draw_circuit_marker(center: Vector2, color: Color) -> void:
	hazards.draw_polyline(PackedVector2Array([center + Vector2(-5, -12), center + Vector2(-15, -12),
		center + Vector2(-15, 12), center + Vector2(-4, 12)]), color, 2.5, true)
	hazards.draw_polyline(PackedVector2Array([center + Vector2(5, -12), center + Vector2(15, -12),
		center + Vector2(15, 12), center + Vector2(4, 12)]), color, 2.5, true)
	hazards.draw_line(center - Vector2(10, 0), center - Vector2(3, 0), color, 3, true)
	hazards.draw_line(center + Vector2(3, 0), center + Vector2(10, 0), color, 3, true)


func _draw_shot_switch(box: Rect2, live: bool, broken := false) -> void:
	var center := box.get_center()
	hazards.draw_rect(box.grow(-2.0), Color("#263848"))
	hazards.draw_rect(box.grow(-2.0), Color("#7c8e99"), false, 3)
	var light := ALERT if live else Color("#506477")
	_draw_circuit_marker(center, light)
	if broken:
		hazards.draw_polyline(PackedVector2Array([center + Vector2(-3, -16), center + Vector2(3, -6),
			center + Vector2(-3, 3), center + Vector2(4, 15)]), Color("#101a27"), 4, true)
	var elapsed: float = clock - relay_breaks.get(center, clock - 1.0)
	for side in [-1.0, 1.0]:
		var lit := live or (broken and elapsed < (.18 if side < 0 else .42))
		hazards.draw_circle(center + Vector2(side * 13, 0), 3, ALERT if lit else Color("#506477"), true)


func _draw_pressure_gauge(at: Vector2, high: bool) -> void:
	hazards.draw_circle(at, 18, Color("#152633"), true)
	hazards.draw_arc(at, 16, PI, TAU, 16, SAFE, 2, true)
	var needle := Vector2(10, -10) if high else Vector2(-10, 5)
	hazards.draw_line(at, at + needle, Color("#e7f6ef"), 3, true)
	for mark in range(3):
		var lit := high and (mark != 2 or sin(clock * 5) > 0) or not high and mark == 0
		hazards.draw_rect(Rect2(at + Vector2(24, 10 - mark * 8), Vector2(10, 4)), SAFE if lit else Color("#3f5663"))


func _draw_tide_paths() -> void:
	var chosen := objective >= pressure_float.required_step
	var high: Vector3 = room["tide_high_deck"]
	var high_ink := Color("#ffc78e") if chosen and not tide_relieved else Color("#758997")
	var low_ink := SAFE if chosen and tide_relieved else Color("#8ba9b4")
	for tread: Vector3 in room["tide_low_decks"]:
		hazards.draw_line(Vector2(tread.x + 4, tread.z), Vector2(tread.y - 4, tread.z), low_ink, 3.0, true)
	hazards.draw_line(Vector2(high.x + 4, high.z), Vector2(high.y - 4, high.z), high_ink, 3.0, true)


func _draw_convoy_approach() -> void:
	var deck: Vector3 = room["convoy_shooting_deck"]
	var ink := Color("#c1dbe4")
	var sign_at := Vector2(deck.x - 7, deck.z - 119)
	hazards.draw_rect(Rect2(sign_at - Vector2(6, 20), Vector2(170, 28)), Color("#192b36"))
	hazards.draw_string(ThemeDB.fallback_font, sign_at,
		tr("CONVOY_SHOOTING_SIGN"), HORIZONTAL_ALIGNMENT_LEFT, 158, 15, ink)
	hazards.draw_line(Vector2(deck.x, deck.z), Vector2(deck.y, deck.z), ink, 4, true)
	var at := stage_platform.position + Vector2(-28, -106)
	hazards.draw_line(at + Vector2(9, 0), at + Vector2(9, 16), Color("#ffd386"), 3, true)
	hazards.draw_polyline(PackedVector2Array([at + Vector2(1, 9), at + Vector2(9, 16),
		at + Vector2(17, 9)]), Color("#ffd386"), 3, true)


func _draw_evacuation_lamps() -> void:
	var doorway := Vector2(evac_goals[0], FLOOR - 125)
	var count := evacuees.size()
	for member in count:
		var at := doorway + Vector2((member - (count - 1) * .5) * 22, 0)
		var arrived := evacuees[member].position.x >= evac_goals[member]
		hazards.draw_rect(Rect2(at - Vector2(8, 10), Vector2(16, 20)), Color("#172735"))
		hazards.draw_rect(Rect2(at - Vector2(5, 7), Vector2(10, 14)), SAFE if arrived else Color("#536673"))
		if arrived:
			hazards.draw_polyline(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(-1, 4), at + Vector2(5, -4)]), Color("#172735"), 2, true)
	if room.has("convoy_blocker") and _evacuated() < count and combat.required_enemies() == 0:
		var last := Vector2.INF
		for member in count:
			if evacuees[member].position.x < evac_goals[member] and evacuees[member].position.x < last.x:
				last = evacuees[member].position
		var terminal: Vector2 = room["tasks"].back()[0] - Vector2(0, 92)
		var side := signf(last.x - terminal.x)
		hazards.draw_line(terminal, terminal + Vector2(side * 42, 0), SAFE, 3, true)
		hazards.draw_polyline(PackedVector2Array([terminal + Vector2(side * 32, -8), terminal + Vector2(side * 42, 0),
			terminal + Vector2(side * 32, 8)]), SAFE, 3, true)


func _draw_optical_switch() -> void:
	var source: Vector2 = room["optical_switch"] - Vector2(0, 55)
	var prism := source + Vector2(34, -103)
	var lane: Rect2 = field_hazards.back()[0]
	var bridge := stage_platform.position - Vector2(stage_platform.width * .5 - 24.0, 0)
	var turret := _crossfire_muzzle(lane, false) - Vector2(0, 42)
	var beam_rail := Vector2(turret.x, prism.y - 22)
	var light := Color("#e2afff") if optical_suppression else Color("#93efff")
	var bridge_line := PackedVector2Array([source, prism, bridge])
	var gun_line := PackedVector2Array([source, prism, beam_rail, turret])
	for gun in [false, true]:
		var icon := source + Vector2(27 if gun else -27, -150)
		var selected: bool = gun == optical_suppression
		var color := light if selected else Color("#728594")
		hazards.draw_rect(Rect2(icon - Vector2(21, 17), Vector2(42, 34)), Color("#182b39"))
		hazards.draw_rect(Rect2(icon - Vector2(21, 17), Vector2(42, 34)), color, false, 3 if selected else 1)
		if gun:
			hazards.draw_rect(Rect2(icon - Vector2(9, 4), Vector2(14, 9)), color, false, 2)
			hazards.draw_line(icon, icon + Vector2(13, -7), color, 3, true)
			hazards.draw_line(icon + Vector2(-10, 10), icon + Vector2(9, -10), color, 2, true)
		else:
			hazards.draw_line(icon - Vector2(13, 2), icon + Vector2(13, -2), color, 3, true)
			for side in [-1.0, 1.0]:
				hazards.draw_line(icon + Vector2(side * 10, -2), icon + Vector2(side * 10, 10), color, 2, true)
	var beam := gun_line if optical_suppression else bridge_line
	hazards.draw_polyline(beam, Color(light, .30), 9, true)
	hazards.draw_polyline(beam, light, 2, true)
	hazards.draw_circle(prism, 8, light, true)
	hazards.draw_arc(bridge, 9, PI, TAU, 16, Color("#93efff"), 2, true)
	hazards.draw_line(turret, turret + Vector2(0, 39), Color("#755b90"), 3, true)
	hazards.draw_rect(Rect2(turret - Vector2(9, 9), Vector2(18, 18)), Color("#e2afff"), false, 2)
	var tread_ink := Color("#d1b8f6") if optical_suppression else Color("#839aa9")
	var opening: Vector2 = floor_gaps[0]
	for tread: Vector3 in room["one_way_ledges"]:
		if tread.x >= opening.y or tread.y <= opening.x:
			continue
		hazards.draw_line(Vector2(tread.x + 4, tread.z), Vector2(tread.y - 4, tread.z), tread_ink, 4, true)
		hazards.draw_line(Vector2(tread.x + 4, tread.z + 7), Vector2(tread.x + 21, tread.z + 7), tread_ink, 2, true)


func _draw_field_hazard(zone: Rect2, kind: StringName, stamp: float, suppressed := false) -> void:
	if kind == &"spikes":
		hazards.draw_rect(Rect2(zone.position.x - 7, zone.end.y - 6, zone.size.x + 14, 6), Color("#503836"))
		var teeth := ceili(zone.size.x / 14.0)
		for i in range(teeth):
			var x := zone.position.x + i * zone.size.x / teeth
			var base := Vector2(x, zone.end.y - 3)
			hazards.draw_colored_polygon(PackedVector2Array([base, base + Vector2(7, -zone.size.y + 4),
				base + Vector2(13, 0)]), Color("#d88765"))
		return
	if kind == &"crossfire":
		var high_active := floori(stamp / CROSSFIRE_HALF_PERIOD) % 2 == 1
		var pulse := fposmod(stamp, CROSSFIRE_HALF_PERIOD)
		var heat := smoothstep(CROSSFIRE_CHARGE, CROSSFIRE_FIRE, pulse) * (1.0 - smoothstep(CROSSFIRE_FIRE, CROSSFIRE_FIRE + .18, pulse))
		for high: bool in [true, false]:
			var muzzle := _crossfire_muzzle(zone, high)
			var turret := combat.crossfire_turrets[muzzle]
			var powered_off := suppressed or _route_stops_gun(high)
			var online: bool = turret["hp"] > 0 and turret["stun"] <= 0.0 and not powered_off
			var accent := CROSSFIRE_HIGH if high else CROSSFIRE_LOW
			var charge := heat if online and high == high_active else 0.0
			HazardArt.crossfire_turret(hazards, turret["pos"], muzzle, zone.end.y,
				accent if turret["flash"] <= 0.0 else Color.WHITE, charge, turret["hp"] <= 0 or powered_off)
			if turret["hp"] > 0:
				var bar := Rect2(Vector2(turret["pos"]) - Vector2(16, 21), Vector2(32, 3))
				hazards.draw_rect(bar, Color("#101821"))
				bar.size.x *= float(turret["hp"]) / turret["max_hp"]
				hazards.draw_rect(bar, accent)
		return
	var elapsed := fposmod(stamp, FIELD_PERIOD)
	var warning := elapsed >= FIELD_WARNING and elapsed < FIELD_START
	var active := elapsed >= FIELD_START and elapsed < FIELD_END
	if kind == &"arc":
		HazardArt.electrodes(hazards, zone, clock, warning, active, Color("#b39bff"))
		return
	if kind == &"ceiling_flame":
		HazardArt.flame_jet(hazards, zone, elapsed, clock, FIELD_WARNING, FIELD_START, FIELD_END, true)
		return
	if kind in [&"steam", &"ceiling_steam"]:
		_draw_steam_jet(zone, warning, active, kind == &"ceiling_steam")
		return
	var accent := Color("#7cd6df")
	if warning:
		HazardArt.strike_marker(hazards, zone, clock, accent)
	if active:
		hazards.draw_rect(zone, Color("#528dba", .34))
		HazardArt.dust_wave(hazards, zone, clock, accent, 1.0)


func _draw_steam_jet(zone: Rect2, warning: bool, active: bool, down: bool) -> void:
	if down:
		HazardArt.jet_mount(hazards, zone)
		hazards.draw_set_transform(Vector2(0, zone.position.y + zone.end.y), 0.0, Vector2(1, -1))
	var outlet := Vector2(zone.get_center().x, zone.end.y - 7)
	var steam := Color("#d6e1de")
	var lamp := ALERT if warning and sin(clock * 24) > 0.0 else (Color("#ff7765") if active else SAFE)
	hazards.draw_rect(Rect2(outlet - Vector2(28, 3), Vector2(56, 10)), Color("#32444e"))
	hazards.draw_line(outlet - Vector2(15, 0), outlet + Vector2(15, 0), steam, 2, true)
	for side: float in [-24.0, 24.0]:
		hazards.draw_circle(outlet + Vector2(side, 0), 3.2, lamp, true)
	if warning:
		hazards.draw_dashed_line(outlet - Vector2(0, 16), Vector2(outlet.x, zone.position.y), Color(ALERT, .47), 2, 8, true)
	if active:
		hazards.draw_line(outlet, Vector2(outlet.x, zone.position.y), Color(steam, .23), zone.size.x * .44, true)
		for i in range(20):
			var step := fposmod(clock * 4 + i * .173, 1.0)
			var at := outlet + Vector2(sin(i * 7 + step * 2) * zone.size.x * .24, -step * (zone.size.y - 7))
			hazards.draw_circle(at, 8 + step * 13, Color(steam, .65 - step * .49), true)
	if down:
		hazards.draw_set_transform(Vector2.ZERO)


func _marker(position: Vector2, color := SAFE) -> void:
	var point := position - Vector2(0, 132 + sin(clock * 4) * 5.0)
	hazards.draw_colored_polygon(PackedVector2Array([point + Vector2(0, -12), point + Vector2(10, 0),
		point + Vector2(0, 12), point + Vector2(-10, 0)]), color)


func _draw_mirrors() -> void:
	var tasks: Array = room["tasks"]
	for i in range(mirror_angles.size()):
		var start: Vector2 = tasks[i][0] - Vector2(0, 86)
		var target: Vector2 = tasks[i + 1][0] - Vector2(0, 86)
		hazards.draw_arc(start, 14, 0, TAU, 24, Color(SAFE, .36), 2.0, true)
		hazards.draw_circle(start, 9, Color("#e5f6ec"))
		if i > objective:
			continue
		var setting := mirror_angles[i]
		var direction := start.direction_to(target) if setting == mirror_steps[i] else Vector2(1, .4 if setting == 2 else (-.4 if setting == 1 else 0)).normalized()
		var output := start + direction * 36.0
		hazards.draw_line(start, output, Color(SAFE, .66), 3, true)
		var back := output - 13 * direction
		hazards.draw_line(output, back + 6 * direction.orthogonal(), SAFE, 2, true)
		hazards.draw_line(output, back - 6 * direction.orthogonal(), SAFE, 2, true)


func _draw_water_jet(rect: Rect2, pulse: float, state: WaterJet, down := false) -> void:
	if down:
		HazardArt.jet_mount(hazards, rect)
		hazards.draw_set_transform(Vector2(0, rect.position.y + rect.end.y), 0.0, Vector2(1, -1))
	var x := rect.get_center().x
	var surface := rect.end.y
	var outlet := Vector2(x, surface - 18)
	var firing := state == WaterJet.FIRING
	var warning := state == WaterJet.WARNING
	var lamp := Color("#74cfa7")
	if firing:
		lamp = Color("#ff7765")
	elif warning:
		lamp = Color("#ffd385") if int((pulse - WATER_WARNING) * 8) % 2 == 0 else Color("#64503b")
	elif state == WaterJet.CLOSED:
		lamp = Color("#485e66")

	if firing:
		var half_width := rect.size.x * .5
		var height := outlet.y - rect.position.y
		var flow := PackedVector2Array()
		var edge := PackedVector2Array()
		var ribbon := PackedVector2Array()
		for row in range(13):
			var rise := float(row) / 12.0
			var center := outlet + Vector2(sin(clock * 16.0 + row * .68) * rise * 4, -rise * height)
			var spread := lerpf(13.0, half_width - 6, rise)
			var width := spread + sin(clock * 24.0 + row * 1.35) * 2.3
			flow.append(center - Vector2(width, 0))
			edge.append(center + Vector2(width, 0))
			ribbon.append(center + Vector2(sin(clock * 30 + row * .55) * 7, 0))
		edge.reverse()
		flow.append_array(edge)
		hazards.draw_colored_polygon(flow, Color("#2999b9c7"))
		hazards.draw_polyline(ribbon, Color("#7de4f7"), 15.0, true)
		hazards.draw_polyline(ribbon, Color("#d8fbff"), 5.5, true)
		for droplet in range(15):
			var rise := fposmod(pulse * 4.5 + droplet * .173, 1.0)
			var shift := sin(droplet * 10.12 + rise * 2.0) * lerpf(12.0, half_width - 2, rise)
			var spot := outlet + Vector2(shift, -rise * height)
			hazards.draw_line(spot, spot + Vector2(shift * .14, 3 + (droplet % 3) * 2),
				Color(0.73, 0.97, 1.0, .9 - rise * .52), 2.0, true)
	elif warning:
		hazards.draw_dashed_line(outlet - Vector2(0, 19), Vector2(x, rect.position.y), Color(lamp, .42), 1.8, 9, true)
		for drop in range(5):
			var rise := fposmod((pulse - WATER_WARNING) * 3.5 + drop * .237, 1.0)
			var spot := outlet + Vector2((drop - 2) * (5.0 + 2.0 * rise), -22.0 * sin(PI * rise))
			hazards.draw_circle(spot, 2.2 - rise, Color(0.59, .88, .95, 1.0 - rise * .7), true)

	hazards.draw_rect(Rect2(x - 37, surface - 8, 74, 8), Color("#152732"))
	hazards.draw_rect(Rect2(x - 26, surface - 16, 52, 11), Color("#597982"))
	hazards.draw_rect(Rect2(x - 19, surface - 22, 38, 6), Color("#91a7aa"))
	hazards.draw_rect(Rect2(x - 13, surface - 21, 26, 4), Color("#173743"))
	for bolt in [-20.0, 20.0]:
		hazards.draw_circle(Vector2(x + bolt, surface - 12), 2.2, Color("#b3d4da"), true)
	for side in [-1.0, 1.0]:
		var light := Vector2(x + side * 30, surface - 9)
		hazards.draw_circle(light, 5.8, Color("#172c34"), true)
		if (warning and lamp.r > .7) or firing:
			hazards.draw_circle(light, 10, Color(lamp, .22), true)
		hazards.draw_circle(light, 3.5, lamp, true)
	if down:
		hazards.draw_set_transform(Vector2.ZERO)


func _draw_scanner() -> void:
	var emitter := Vector2(scanner_zone.get_center().x, scanner_zone.position.y - 57)
	var light := ALERT if alarm_raised else Color("#eab26d")
	hazards.draw_line(emitter - Vector2(0, 44), emitter - Vector2(0, 7), Color("#597480"), 7, true)
	hazards.draw_circle(emitter, 16, Color("#293947"), true)
	hazards.draw_arc(emitter, 10, 0, TAU, 24, Color("#8497a0"), 2.3, true)
	hazards.draw_circle(emitter, 5.5, light if objective == 0 else Color("#50656d"), true)
	if objective > 0:
		return
	var left := scanner_zone.position
	var right := scanner_zone.end
	var cone := PackedVector2Array([
		emitter + Vector2(-5, 7), Vector2(left.x, right.y),
		Vector2(right.x, right.y), emitter + Vector2(5, 7),
	])
	hazards.draw_colored_polygon(cone, Color(light, .21 if alarm_raised else .11))
	var sweep := lerpf(left.x, right.x, .5 + sin(clock * 2.76) * .5)
	hazards.draw_line(emitter + Vector2(0, 7), Vector2(sweep, right.y), Color(light, .74), 2, true)
	var pulse := lerpf(left.y, right.y, fposmod(clock * 2.2, 1.0))
	hazards.draw_dashed_line(Vector2(left.x, pulse), Vector2(right.x, pulse), Color(light, .67), 1.75, 7, true)


func _draw_heater(x: float) -> void:
	var foot := Vector2(x, FLOOR)
	hazards.draw_arc(foot, 85, PI, TAU, 36, Color(ALERT, .29), 1.7, true)
	for row in range(3):
		var coil := foot + Vector2(0, -24 - row * 5)
		hazards.draw_line(coil - Vector2(14, 0), coil + Vector2(14, 0), Color("#482c28"), 4, true)
		hazards.draw_line(coil - Vector2(11, 0), coil + Vector2(11, 0), Color("#ffc475"), 1.7, true)
	for plume in range(5):
		var age := fposmod(clock * .97 + plume * .207, 1.0)
		var center := foot + Vector2((plume - 2.0) * 11 + sin(age * 9 + plume) * 4, -33.0 - age * 41.0)
		hazards.draw_circle(center, 2.0 + age * 3, Color(ALERT, .36 * (1.0 - age)), true)


func _draw_charge_path(lane: Rect2, tint: Color, direction: float) -> void:
	for x in range(int(lane.position.x) + 30, int(lane.end.x) - 10, 64):
		var middle := Vector2(x, lane.end.y - 15)
		var tail := middle - Vector2(direction * 11, 0)
		hazards.draw_polyline(PackedVector2Array([
			tail - Vector2(0, 6), middle, tail + Vector2(0, 6),
		]), Color(tint, .58 + sin(clock * 15 + x * .018) * .23), 2.8, true)


func _draw_sweep() -> void:
	if sweep_entry > 0.0 and sweep_entry < SWEEP_ENTRY_TIME:
		var tread := Rect2(landmark.position.x - 12, FLOOR - 25, 144, 25)
		HazardArt.dust_wave(hazards, tread, clock, Color("#bbaea2"), -1.0)
	if not _sweep_engaged():
		return
	var phase := _sweep_phase()
	match _sweep_attack():
		DrillAttack.CHARGE:
			if phase >= SWEEP_WARNING and phase < SWEEP_START:
				_draw_charge_path(Rect2(SWEEP_LIMITS.x - 85, FLOOR - 42, SWEEP_LIMITS.y - SWEEP_LIMITS.x + 170, 42),
					ALERT, _sweep_direction())
			elif phase >= SWEEP_START and phase < SWEEP_STOP:
				HazardArt.dust_wave(hazards, _sweep_rect(), clock, ALERT, _sweep_direction())
		DrillAttack.CUTTERS:
			if phase >= SWEEP_WARNING and phase < SWEEP_START + .54:
				var side := 1.0 if landmark.flip_h else -1.0
				var muzzle := _boss_foot() + Vector2(side * 191, -73)
				var power := smoothstep(SWEEP_WARNING, SWEEP_START, phase)
				hazards.draw_circle(muzzle, 13 + power * 12, Color("#8bd8ff", power * .24), true)
				hazards.draw_arc(muzzle, 13 + power * 9, clock * 11, clock * 11 + PI * 1.6,
					24, Color("#b4e9ff", .25 + power * .65), 3.1, true)
		DrillAttack.VENTS:
			for vent in range(3):
				var elapsed := phase - vent * SWEEP_VENT_SPACING
				HazardArt.flame_jet(hazards, _sweep_vent(vent), elapsed, clock, SWEEP_WARNING,
					SWEEP_START, SWEEP_START + SWEEP_VENT_DURATION)
		DrillAttack.OVERDRIVE:
			if phase >= SWEEP_WARNING and phase < SWEEP_OVERDRIVE_STOP + .24:
				_draw_drill_overdrive(phase)


func _draw_drill_overdrive(phase: float) -> void:
	var power := smoothstep(SWEEP_WARNING, SWEEP_START, phase) * (1.0 - smoothstep(SWEEP_OVERDRIVE_STOP, SWEEP_OVERDRIVE_STOP + .24, phase))
	var nose := _boss_foot() + Vector2(133, -110)
	var tint := Color("#84eaff")
	hazards.draw_circle(nose, 62 + power * 50, Color(tint, .18 * power), true)
	for i in range(3):
		var start := clock * (5 + i) + i * 2.2
		hazards.draw_arc(nose, 31 + i * 16 + power * 16, start, start + PI * 1.14,
			28, Color(tint.lerp(Color.WHITE, i * .21), power * (.88 - i * .16)), 3.5, true)
		var direction := Vector2.from_angle(-.88 + i * .84 + .23 * sin(clock * 14 + i))
		var branch := PackedVector2Array()
		for segment in range(7):
			var distance := power * (18 + segment * (12 + i * 2))
			var flicker := sin(clock * 58 + segment * 4 + i) * 13.0 * power
			branch.append(nose + direction * distance + direction.orthogonal() * flicker)
		hazards.draw_polyline(branch, Color(tint, .28 * power), 9, true)
		hazards.draw_polyline(branch, Color("#dcfaff", .81 * power), 2.2, true)
	for i in range(3):
		var elapsed := phase - SWEEP_START - .26 * i
		if elapsed >= 0.0 and elapsed < .36:
			var fade := 1.0 - elapsed / .36
			var pulse := nose + Vector2(45 + elapsed * 50, 31)
			hazards.draw_circle(pulse, 22 + elapsed * 155, Color("#ffd4a0", fade * .17), true)
			hazards.draw_arc(pulse, 14.0 + elapsed * 183, -.75 * PI, .75 * PI,
				32, Color("#ecfbff", .72 * fade), 4.8, true)
	if phase >= SWEEP_START and phase < SWEEP_OVERDRIVE_STOP:
		HazardArt.dust_wave(hazards, _sweep_rect(), clock, tint, 1.0)


func _draw_boss_machine() -> void:
	var operating := boss_health > 0
	var firing := _striking()
	var foot := _boss_foot()
	if operating and machine_kind == &"archive":
		var node := foot - Vector2(0, 54)
		var exposed := _core_open()
		var phase := _arena_phase()
		var window := _arena_window(phase)
		var charging := _in_arena() and phase >= window.x and phase < window.z
		var core: Color = SAFE if exposed else Archive.COLORS[_archive_attack()] if charging else Color("#9f76e5")
		hazards.draw_circle(node, 18, Color("#1f2a3a"), true)
		hazards.draw_circle(node, 11, Color(core, .76 if exposed or firing else .29), true)
		hazards.draw_arc(node, 20, 0, TAU, 28, core, 2.8, true)
	if machine_kind == &"hydra":
		_draw_hydra(foot, operating)
		return
	var attack_phase := _arena_phase()
	var warning := _in_arena() and attack_phase >= _arena_warning() and attack_phase < ARENA_START
	var charge := smoothstep(_arena_warning(), ARENA_START, attack_phase)
	if Colossus.available(machine_kind):
		var side := Colossus.side_for(strike_x, foot.x)
		var attack := Colossus.move(machine_kind, colossus_clock)
		var zones := _arena_zones()
		var pose := charge * (1.0 - smoothstep(ARENA_STOP, Colossus.PERIOD - .06, attack_phase)) if operating else 0.0
		var arm_mask := 3
		if machine_kind == &"twins":
			arm_mask = 0
			for arm in twin_arm_health.size():
				if twin_arm_health[arm] > 0:
					arm_mask |= 1 << arm
					if operating and _in_arena():
						var rail := _twin_arm_rect(arm)
						var bar := Rect2(rail.position + Vector2(17.0, 19.0), Vector2(48, 6))
						hazards.draw_rect(bar.grow(2), Color("#182531"))
						bar.size.x *= float(twin_arm_health[arm]) / TWIN_ARM_HEALTH
						hazards.draw_rect(bar, Color("#eac58d"))
		var nozzle: Vector2
		if machine_kind == &"command":
			nozzle = _draw_gate_warden(foot, zones, pose, operating, firing)
		else:
			nozzle = Colossus.draw_machine(hazards, machine_kind, foot, clock, Colossus.slot(machine_kind, colossus_clock),
				attack, zones, side, pose, operating, firing, arm_mask)
		if machine_kind in [&"skull", &"command"] and _core_open():
			var height := 123 if machine_kind == &"skull" else 150
			var core := foot - Vector2(0, height)
			hazards.draw_circle(core, 33, Color(SAFE, .23), true)
			hazards.draw_arc(core, 28, clock * 4.0, clock * 4.0 + 5.1, 30, SAFE, 3.2, true)
		if operating and boss_motion != 0.0 and machine_kind in [&"skull", &"twins"]:
			var tread := Rect2(foot.x - boss_motion * 134 - 43, FLOOR - 27, 86, 27)
			HazardArt.dust_wave(hazards, tread, clock, Color("#a6c4d6"), -boss_motion)
		var rift_reset := (attack == &"rift" and _in_arena()
			and attack_phase >= ARENA_START + Colossus.RIFT_PAUSE.x
			and attack_phase < ARENA_START + Colossus.RIFT_PAUSE.y)
		if warning or firing or rift_reset:
			if machine_kind == &"command" and not firing and attack in [&"shards", &"laser"]:
				Colossus.draw_command_warning(hazards, attack, zones, nozzle, clock)
			else:
				Colossus.draw_attack(hazards, attack, zones, nozzle, side, clock, attack_phase - ARENA_START, firing)
		if operating and _serpent_second_geyser() and attack_phase >= SERPENT_SECOND_WARNING and attack_phase < SERPENT_SECOND_END:
			Colossus.draw_attack(hazards, &"geyser", _serpent_second_zones(), nozzle, side, clock,
				attack_phase - SERPENT_SECOND_START, attack_phase >= SERPENT_SECOND_START)
		if (operating and machine_kind == &"serpent" and colossus_clock >= Colossus.PERIOD * 3 and attack == &"laser"
				and attack_phase >= ARENA_STOP and attack_phase < SERPENT_BACKWASH + .19):
			var charge_up := smoothstep(ARENA_STOP, SERPENT_BACKWASH, attack_phase)
			var flare := foot + Vector2(side * 194, -24)
			for ring in range(3):
				var start := clock * 10 + ring
				hazards.draw_arc(flare, 13 + ring * 12 + charge_up * 12.0, start, start + PI * 1.4,
					24, Color("#80f7df", .26 + charge_up * .42), 3.0, true)
		return
	if machine_kind == &"drill" and operating:
		var phase := _sweep_phase()
		charge = smoothstep(SWEEP_WARNING, SWEEP_START, phase) * (1.0 - smoothstep(SWEEP_START, SWEEP_STOP, phase))
		firing = _sweep_engaged() and phase >= SWEEP_START and phase < SWEEP_STOP
		if _sweep_engaged() and phase >= SWEEP_STOP:
			var vent := foot + Vector2(-13 if landmark.flip_h else 13, -75)
			hazards.draw_circle(vent, 17, Color(SAFE, .28), true)
			hazards.draw_arc(vent, 12, clock * 5, clock * 5 + PI * 1.45, 25, SAFE, 2.3, true)
	BossArt.draw_systems(hazards, machine_kind, foot, clock, charge if operating else 0.0, firing, operating, landmark.flip_h)


func _draw_hydra(foot: Vector2, operating: bool) -> void:
	var phase := _arena_phase()
	var window := _arena_window(phase)
	var attack := _hydra_attack()
	var rushing := attack == HydraAttack.RUSH
	var pose := 0.0
	var rush := 0.0
	var flash := 0.0
	if operating and _in_arena():
		var windup := smoothstep(window.x, window.y, phase)
		if rushing:
			rush = windup * (1.0 - smoothstep(window.z, Colossus.PERIOD, phase))
		else:
			var release := HYDRA_SECOND_FAN if window == HYDRA_REPEATED_FAN else window.y
			pose = windup * (1.0 - smoothstep(release + .12, window.z, phase))
			var flash_start := HYDRA_SECOND_FAN if release == HYDRA_SECOND_FAN and phase >= release else window.y
			if phase >= flash_start:
				flash = 1.0 - smoothstep(flash_start, flash_start + .12, phase)
			if release == HYDRA_SECOND_FAN and phase >= window.x and phase < window.z:
				var reactor := foot - Vector2(0, 88)
				for ring in range(3):
					var radius := 36 + ring * 15 + flash * 18
					var start := clock * (4 + ring) + PI * ring * .6
					hazards.draw_arc(reactor, radius, start, start + PI * 1.1, 36,
						Color("#deabff", (.54 + .36 * flash) * pose), 3.8, true)
	Colossus.draw_hydra(hazards, foot, clock, attack, hydra_side, pose, rush, flash, operating)
	if operating and boss_motion != 0.0:
		var width := 144.0 if rushing and _striking() else 86.0
		var tread := Rect2(foot.x - boss_motion * 160 - width * .5, FLOOR - 26, width, 26)
		HazardArt.dust_wave(hazards, tread, clock, Color("#a6c4d6"), -boss_motion)
	if _core_open():
		hazards.draw_circle(foot - Vector2(0, 86), 24, Color(SAFE, .46), true)


func _draw_gate_warden(foot: Vector2, zones: Array[Rect2], pose: float, power: bool, firing: bool) -> Vector2:
	var center := foot - Vector2(0, 150)
	BossArt.draw_systems(hazards, &"command", foot, clock, pose, firing, power)
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var shoulder := foot + Vector2(side * 131, -149)
		var wrist := foot + Vector2(side * 167, -52 if power else -17)
		if pose > 0.0:
			var zone := zones[mini(i, zones.size() - 1)]
			var reach := clampf(zone.get_center().x, foot.x - 320.0, foot.x + 320.0) if zones.size() > 1 else center.x + side * 215.0
			wrist = wrist.lerp(Vector2(reach, zone.position.y - 20), pose)
		BossArt.arm(hazards, shoulder, wrist, side, firing)
	return center


func _panel(parent: Node, rect: Rect2, color := Color("#101a27ed")) -> ColorRect:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = color
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel


func _label(parent: Node, rect: Rect2, font_size: int, color := Color("#edf4f6")) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _build_interface() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var header := _panel(ui, Rect2(25, 21, 742, 118))
	heading = _label(header, Rect2(17, 9, 705, 22), 16, ALERT)
	area = _label(header, Rect2(17, 34, 705, 36), 27)
	advice = _label(header, Rect2(17, 78, 704, 30), 18, SAFE)
	boss_panel = _panel(ui, Rect2(781, 21, 255, 78))
	boss_status = _label(boss_panel, Rect2(15, 12, 225, 25), 16)
	boss_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_meter = ProgressBar.new()
	boss_meter.position = Vector2(15, 47)
	boss_meter.size = Vector2(225, 11)
	boss_meter.show_percentage = false
	boss_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_fill = StyleBoxFlat.new()
	boss_fill.bg_color = ALERT
	boss_meter.add_theme_stylebox_override("fill", boss_fill)
	boss_panel.add_child(boss_meter)
	evacuation_panel = _panel(ui, Rect2(781, 21, 255, 78))
	evacuation_panel.hide()
	evacuation_status = _label(evacuation_panel, Rect2(12, 6, 231, 66), 22, SAFE)
	evacuation_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	evacuation_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	navigation = Node2D.new()
	ui.add_child(navigation)
	navigation.draw.connect(_draw_navigation)
	readout = _label(ui, Rect2(27, 146, 990, 25), 17, SAFE)
	readout.add_theme_color_override("font_outline_color", Color("#101820"))
	readout.add_theme_constant_override("outline_size", 5)
	threat_tip = _label(ui, Rect2(27, 174, 730, 24), 15, ALERT)
	threat_tip.add_theme_color_override("font_outline_color", Color("#101820"))
	threat_tip.add_theme_constant_override("outline_size", 5)
	gear_tip = _label(ui, Rect2(27, 199, 730, 24), 16, SAFE)
	gear_tip.add_theme_color_override("font_outline_color", Color("#101820"))
	gear_tip.add_theme_constant_override("outline_size", 5)
	var footer := _panel(ui, Rect2(25, 639, 1230, 57))
	radio = _label(footer, Rect2(16, 8, 1186, 22), 17, SAFE)
	var controls := _label(footer, Rect2(16, 30, 1140, 22), 13)
	controls.text = "JOURNEY_ACTIONS"
	prompt = _label(ui, Rect2(290, 597, 700, 35), 19)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_outline_color", Color("#101820"))
	prompt.add_theme_constant_override("outline_size", 7)
	var back := Button.new()
	back.text = "TITLE_MENU"
	back.position = Vector2(1056, 102)
	back.size = Vector2(199, 34)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file(Progress.TITLE_SCENE))
	ui.add_child(back)
	var locale := OptionButton.new()
	var language = get_node("/root/Language")
	for name: String in language.NAMES:
		locale.add_item(name)
	locale.select(language.LOCALES.find(TranslationServer.get_locale()))
	locale.position = Vector2(1056, 54)
	locale.size = Vector2(199, 34)
	locale.focus_mode = Control.FOCUS_NONE
	locale.item_selected.connect(language.select)
	ui.add_child(locale)
