extends SceneTree
const Route = preload("res://journey_route.gd")
const Progress = preload("res://journey_progress.gd")
var scene
var failures := 0
var checks := 0
func _initialize():
	call_deferred("run")
func check(ok, description):
	checks += 1
	if ok:
		print("PASS ",description)
	else:
		failures += 1
		push_error("FAIL "+description)
func room_index(id):
	for i in Route.ROOMS.size():
		if Route.ROOMS[i].id==id:
			return i
	return -1
func load_room(id):
	Progress.test_record=ConfigFile.new()
	Progress.store(room_index(id),2,10)
	change_scene_to_file("res://journey.tscn")
	await scene_changed
	scene=current_scene
	scene.set_physics_process(false)
	await physics_frame
func run():
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")):
		quit(2)
		return
	for id in ["05-1","05-1A","05-2","05-3","05-4","06-1","06-2","06-3","06-3A","06-4","06-5","E-00"]:
		await load_room(id)
		check(scene.world.has_node("LateContent"),id+" mounts a concrete prototype component")
	await mechanics()
	print("LATE CHECKS ",checks," FAILURES ",failures)
	quit(1 if failures else 0)

func mechanics():
	await load_room("05-1")
	var content=scene.world.get_node("LateContent")
	check(scene.heat_sources==scene.extension["heaters"]+[156.0],"outer-wall station sequence remains separate from the heated back route")
	scene._finish_objective(scene.room.tasks[0],false)
	content._sync()
	check(scene.heat_sources.has(835.0) and not scene.heat_sources.has(2240.0),"first supply warms the next station, not every distant station")
	await load_room("05-1A")
	check(scene.room.gaps[0].y-scene.room.gaps[0].x>600,"ferry gap cannot be bypassed by one ordinary full sprint jump")
	check(scene.stage_platform.stalled,"heated ferry initially waits for a rider")
	check(scene.room.midpoint[0]==2 and scene.room.midpoint[1].x>scene.room.gaps[0].y,"ferry checkpoint is fixed ground after the real gap")
	await load_room("05-2")
	var wall=scene.combat._wall_between(Vector2(1500,535),Vector2(1670,535))
	check(not wall.is_empty(),"mortar choice uses real cover that blocks a direct pulse")
	await load_room("05-3")
	content=scene.world.get_node("LateContent")
	var before=scene.field_hazards.size()
	for i in range(2):
		scene._finish_objective(scene.room.tasks[i],false)
	content._sync()
	check(scene.field_hazards.size()==before-1 and not scene.field_hazards.any(func(h):return h[0].position.x==913),"sealing the cabin cuts only its linked return steam")
	await load_room("06-1")
	scene.operations.corona_route="uplink"
	check(scene._route_stops_hazard(&"ceiling_steam") and not scene._route_stops_hazard(&"arc"),"communications route disables the actual high demonstration")
	scene.operations.corona_route="perimeter"
	check(scene._route_stops_hazard(&"arc") and not scene._route_stops_hazard(&"ceiling_steam"),"ground route disables the actual low demonstration")
	await load_room("06-2")
	check(scene.room.midpoint==[3,Vector2(1968,482)],"existing relay-after checkpoint remains unchanged")
	check(not scene.combat._wall_between(Vector2(2240,440),Vector2(2240,478)).is_empty(),"the final defense has a real alternate upper shooting deck")
	await load_room("06-3")
	check(scene.CORE_WINDOWS[&"command"]==Vector2(3.21,.88),"two-pass fight retains its exact original core timing")
	await load_room("06-3A")
	content=scene.world.get_node("LateContent")
	var parts=scene.scrap
	scene._finish_objective(scene.room.tasks[0],false)
	content._sync()
	check(not scene.field_hazards.any(func(h):return h[0].position.x==615) and scene.scrap==parts,"first feeder cuts its own gun lane without granting kill loot")
	check(scene.room.midpoint==[3,Vector2(1392,590)],"third feeder checkpoint remains unchanged")
	await load_room("06-4")
	content=scene.world.get_node("LateContent")
	check(not content.retreat_open() and scene.combat.relay_target.has_area(),"retreat telegraph starts locked and still has a shootable actual relay")
	check(scene.HYDRA_RETREAT < -1400,"existing full retreat length is preserved")
	await load_room("06-5")
	check(scene.room.midpoint==[2,Vector2(1910,590)] and scene.escape_timer<0,"airlock-before checkpoint and inactive countdown are preserved")
	check(scene.room.one_way_ledges.size()==3 and scene.room.one_way_ledges.back()==Vector3(2632,2732,502),
		"three optional rescue perches include a bypass above the last spikes")
	for i in range(3):
		scene._finish_objective(scene.room.tasks[i],false)
	check(scene.escape_timer==38.0 and scene.evacuees.size()==5,"airlock still starts exactly 38 seconds and five groups")
	await load_room("E-00")
	content=scene.world.get_node("LateContent")
	check(content.port_clearance()==[false,false,false],"quarantine starts with three unearned clearances")
	scene.objective=1
	check(content.port_clearance()==[true,false,false],"scan earns only the inspection lamp")
	scene.port_signal_cut=true
	check(content.port_clearance()==[true,true,false],"cutting pursuit signal does not prematurely open the berth")
	scene.objective=scene.room.tasks.size()
	check(content.port_clearance()==[true,true,true],"only actual final berth stage earns the third clearance")
	var ending=load("res://coastal_epilogue.gd")
	check(ending.DURATION==74.0 and ending.WATCH is Texture2D,"watch-memory insert keeps the existing 74-second ending")
