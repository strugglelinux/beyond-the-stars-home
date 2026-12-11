extends SceneTree

const Journey = preload("res://journey.gd")
const Route = preload("res://journey_route.gd")
const Progress = preload("res://journey_progress.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Progress.test_record = ConfigFile.new()
	change_scene_to_file("res://journey.tscn")
	await scene_changed
	var scene: Journey = current_scene
	scene.set_physics_process(false)
	var player := scene.sound.music
	var track := player.stream as AudioStreamWAV
	check(track.resource_path == "res://audio/TechTalk.wav" and track.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and track.loop_begin == 0 and absi(track.loop_end - roundi(track.get_length() * track.mix_rate)) < 2 and track.get_length() > 90.0,
		"the supplied recording is configured to loop from the beginning")
	check(player.bus == &"Music" and scene.sound.pulse.bus == &"SFX", "music and sound effects use separate buses")

	for index in range(Route.ROOMS.size() - 1):
		player.seek(12.0)
		scene._load_room(index)
		scene.set_physics_process(false)
		check(player.playing and player.stream == track and player.get_playback_position() >= 11.9,
			"%s preserves the same track and playback position" % scene.room["id"])
		await process_frame

	player.seek(track.get_length() - .2)
	await create_timer(.5).timeout
	check(player.playing and player.get_playback_position() < 1.0, "TechTalk wraps into its next cycle")
	scene._load_room(Route.ROOMS.size() - 3)
	scene._advance()
	check(scene.flying and not player.playing and scene.flight.engines.playing,
		"the flight to Earth stops the background track and plays engine sounds")
	scene.flight.elapsed = .5
	scene.flight.skip()
	check(scene.room["id"] == "E-00" and player.playing and player.stream == track,
		"the quarantine pier starts TechTalk again")
	scene._advance()
	check(is_instance_valid(scene.epilogue) and not player.playing, "the Earth epilogue starts silently")
	scene.epilogue.finish()
	check(not player.playing, "the ending card stays silent")
	scene.queue_free()
	await process_frame
	await process_frame
	quit()


func check(condition: bool, description: String) -> void:
	if not condition:
		push_error("FAIL " + description)
		quit(1)
		assert(false, description)
	print("PASS ", description)
