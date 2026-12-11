extends "res://tests/branch_grayboxes_smoke.gd"

func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")):
		quit(2)
		return
	log_file=FileAccess.open("user://late_input.jsonl",FileAccess.WRITE)
	Progress.test_record=null
	await ferry_input()
	await retreat_input()
	await port_input()
	finish()

func ferry_input():
	scenario="heated-ferry"
	Progress.store(room_index("05-1A"),2,3)
	await reload_scene()
	await walk_to(scene.room.tasks[0][0].x,true)
	await interact()
	check(scene.objective==1,"actual E connects the heat trunk")
	await walk_to(scene.room.tasks[1][0].x,true)
	Input.action_press("prone")
	Input.action_press("interact")
	for i in range(300):
		await frames(1)
		if scene.objective!=1:
			break
	Input.action_release("interact")
	Input.action_release("prone")
	check(scene.objective==2,"actual E powers the ferry exchange")
	scene.health=7
	record("fixture","full starting health at the ferry approach; enemies and hazards remain active")
	await walk_to(970)
	await jump_to(scene.stage_platform.launch.x)
	var ferry=scene.stage_platform
	var content=scene.world.get_node("LateContent")
	check(content.ferry_boarded and not ferry.stalled,"real physical boarding releases the heated ferry")
	var rode=false
	for i in range(420):
		await frames(1)
		if scene.pilot.is_on_floor() and ferry.position.distance_to(ferry.berth)<3:
			rode=true
			break
	check(rode,"actual rider travels the widened gap on the heated ferry")
	await jump_to(scene.room.midpoint[1].x,true)
	check(scene.pilot.is_on_floor() and scene.pilot.position.x>scene.room.gaps[0].y,"rider physically lands at the far warm station")
	Input.action_press("prone")
	for i in range(100):
		await frames(1)
		if scene.middle_snapshot.get("step",-1)==2:
			break
	Input.action_release("prone")
	check(scene.middle_snapshot.get("step",-1)==2,"real far-bank landing saves the preparation checkpoint")
	var cached=scene.stage_platform.cache_released
	await restore_key()
	check(scene.objective==2 and scene.stage_platform.cache_released==cached,"R retains ferry stage and consumed cache")
	await reload_scene()
	check(scene.objective==2 and scene.stage_platform.cache_released==cached,"disk reload retains ferry stage and consumed cache")
	var initial=scene.stage_platform.position
	await frames(100)
	check(scene.stage_platform.position.distance_to(initial)>30 and not scene.stage_platform.stalled,"restored ferry keeps returning so either bank can retrieve it")

func retreat_input():
	scenario="retreat-unlock"
	Progress.store(room_index("06-4"),2,3)
	await reload_scene()
	await walk_to(250)
	Input.action_press("move_left")
	await frames(1)
	Input.action_release("move_left")
	Input.action_press("fire")
	await frames(80)
	Input.action_release("fire")
	check(scene.world.get_node("LateContent").retreat_open(),"actual leftward J unlocks the visible retreat deck")
	await walk_to(-420)
	check(scene.pilot.position.x < -350 and scene.pilot.is_on_floor(),"unlocked bright retreat deck is real walkable ground")

func port_input():
	scenario="quarantine-signal"
	var index=room_index("E-00")
	Progress.store(index,2,3,0,-1,0,{"step":2,"defeated":cleared_ids(index,1),"platform_cache":true,"port_signal_cut":false})
	record("fixture","start at the legitimate outer quarantine checkpoint after the first solution")
	await reload_scene()
	check(scene.world.get_node("LateContent").port_clearance()==[true,false,false],"outer checkpoint has inspection permission but no signal or berth clearance")
	await walk_to(1595)
	await jump_to(1900,true)
	await walk_to(2140)
	await frames(60)
	Input.action_press("move_left")
	await frames(1)
	Input.action_release("move_left")
	Input.action_press("fire")
	await frames(80)
	Input.action_release("fire")
	check(scene.port_signal_cut and scene.world.get_node("LateContent").port_clearance()==[true,true,false],"actual J signal cut earns signal clearance without prematurely opening berth")
