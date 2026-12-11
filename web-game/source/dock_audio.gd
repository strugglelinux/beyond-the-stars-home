extends Node2D

const WALK := [preload("res://audio/walk_1.wav"), preload("res://audio/walk_2.wav"),
	preload("res://audio/walk_3.wav")]
const RUN := [preload("res://audio/run_1.wav"), preload("res://audio/run_2.wav"),
	preload("res://audio/run_3.wav")]
const TAKEOFF := preload("res://audio/jump_takeoff.wav")
const LANDING := preload("res://audio/jump_landing.wav")
const PULSE := preload("res://audio/pulse_tool.wav")
const LASER := preload("res://audio/security_laser.wav")
const BLAST := preload("res://audio/enemy_explosion.wav")
const DRILL_BLAST := preload("res://audio/drill_explosion.wav")
const CANNON := preload("res://audio/security_cannon.wav")
const DRILL_ATTACKS := {
	&"windup": preload("res://audio/drill_windup.wav"),
	&"ram": preload("res://audio/drill_ram.wav"),
	&"column": preload("res://audio/drill_column.wav"),
	&"low": preload("res://audio/drill_low.wav"),
	&"high": preload("res://audio/drill_high.wav"),
}
const TRAPS := {
	&"spikes": preload("res://audio/trap_spikes.wav"),
	&"flame": preload("res://audio/trap_flame.wav"),
	&"pit": preload("res://audio/trap_pit.wav"),
	&"arc": DRILL_ATTACKS[&"column"],
}
# Tech Talk by Jason Shaw (Audionautix), used under CC BY 4.0.
# Source: https://audionautix.com/free-music/techno
# License: https://creativecommons.org/licenses/by/4.0/
# The WAV import uses the supplied TechTalk.mp3 with the web sampler's forward loop.
const BACKGROUND_MUSIC := preload("res://audio/TechTalk.wav")

var music := AudioStreamPlayer.new()
var music_fade: Tween
var boots := AudioStreamPlayer.new()
var takeoff := AudioStreamPlayer.new()
var landing := AudioStreamPlayer.new()
var pulse := AudioStreamPlayer.new()
var hazard := AudioStreamPlayer.new()
var lasers: Array[AudioStreamPlayer2D] = []
var foot_index := 0
var next_laser := 0


func _ready() -> void:
	music.stream = BACKGROUND_MUSIC
	music.bus = &"Music"
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	for player: AudioStreamPlayer in [boots, takeoff, landing, pulse, hazard]:
		player.bus = &"SFX"
	boots.volume_db = -7.0
	boots.max_polyphony = 3
	add_child(boots)
	takeoff.stream = TAKEOFF
	takeoff.volume_db = -9.0
	add_child(takeoff)
	landing.stream = LANDING
	add_child(landing)
	pulse.stream = PULSE
	pulse.volume_db = -8.0
	pulse.max_polyphony = 4
	add_child(pulse)
	hazard.volume_db = -7.0
	add_child(hazard)
	for index in range(5):
		var emitter := AudioStreamPlayer2D.new()
		emitter.bus = &"SFX"
		emitter.stream = LASER
		emitter.max_distance = 920.0
		emitter.attenuation = 1.05
		emitter.volume_db = -8.0
		add_child(emitter)
		lasers.append(emitter)


func _exit_tree() -> void:
	stop_music()
	boots.stop()
	takeoff.stop()
	landing.stop()
	pulse.stop()
	hazard.stop()
	for emitter in lasers:
		emitter.stop()


func play_step(running: bool) -> void:
	var clips := RUN if running else WALK
	boots.stream = clips[foot_index % clips.size()]
	boots.play()
	foot_index += 1


func play_takeoff() -> void:
	takeoff.play()


func play_landing(impact: float) -> void:
	landing.volume_db = lerpf(-14.0, -6.5, smoothstep(235.0, 690.0, impact))
	landing.play()


func play_pulse() -> void:
	pulse.play()


func play_laser(at: Vector2) -> void:
	var emitter := lasers[next_laser]
	next_laser = (next_laser + 1) % lasers.size()
	emitter.global_position = at
	emitter.play()


func play_cannon(at: Vector2) -> void:
	_play_at(CANNON, at, 1380.0, -7.5)


func play_trap(kind: StringName) -> void:
	hazard.stream = TRAPS[kind]
	hazard.play()


func play_drill_attack(at: Vector2, cue: StringName) -> void:
	var volume := -10.0 if cue == &"windup" else -7.5
	_play_at(DRILL_ATTACKS[cue], at, 1530.0, volume)


func play_explosion(at: Vector2, heavy: bool) -> void:
	_play_at(DRILL_BLAST if heavy else BLAST, at, 1550.0 if heavy else 1000.0, -5.0 if heavy else -7.0)


func _play_at(clip: AudioStream, at: Vector2, reach: float, volume: float) -> void:
	var player_2d := AudioStreamPlayer2D.new()
	player_2d.bus = &"SFX"
	player_2d.stream = clip
	player_2d.max_distance = reach
	player_2d.attenuation = 0.85
	player_2d.volume_db = volume
	add_child(player_2d)
	player_2d.global_position = at
	player_2d.finished.connect(player_2d.queue_free, CONNECT_ONE_SHOT)
	player_2d.play()


func start_music() -> void:
	if music.playing:
		return
	music.volume_linear = 0.0
	music.play()
	music_fade = create_tween()
	music_fade.tween_property(music, "volume_linear", db_to_linear(-13.5), .7)


func stop_music() -> void:
	if music_fade and music_fade.is_running():
		music_fade.kill()
	music.stop()
