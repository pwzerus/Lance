extends SceneTree
## Portable production Main/Battle startup regression. Actual engine input,
## natural countdown, finite controls and replay. No candidate/history dependency.
const Model123=preload("res://scripts/core/joust_match.gd")
const DT123=1.0/120.0
var folder123=""
var failures123:Array=[]
var rows123:Array=[]
var sources123:Dictionary={}
var construction123:Array=[]
var main123
var pictures123:Array=[]
var saves123:Dictionary={}
var checks123=0
var observed_battles123:Array=[]
var orphan_before123=0

func _initialize()->void:call_deferred("run")

func check123(value:bool,message:String)->void:
	checks123+=1
	if not value and message not in failures123:failures123.append(message)

func capture_sources123(path:String)->void:
	var directory=DirAccess.open(path)
	if directory==null:check123(false,"Production source directory missing");return
	for child in directory.get_directories():capture_sources123(path.path_join(child))
	for name in directory.get_files():
		if name.ends_with(".gd") or name.ends_with(".json"):
			var source=path.path_join(name);sources123[source]=FileAccess.get_sha256(source)

func verify123()->bool:
	var production:Script=load("res://scripts/core/joust_match.gd")
	var battle_script:Script=load("res://scripts/battle.gd")
	if production==null or production!=Model123 or not production.can_instantiate() or battle_script==null or not battle_script.can_instantiate():return false
	var mounted:Variant=production.get_script_constant_map().get("Mounted115")
	if not mounted is Script or mounted.resource_path!="res://scripts/core/mounted_body115.gd":return false
	var body:Variant=mounted.get_script_constant_map().get("Body")
	if not body is Script or body.resource_path!="res://scripts/visual/rider_body114.gd":return false
	capture_sources123("res://scripts");capture_sources123("res://data")
	for path in ["res://project.godot","res://scenes/main.tscn",get_script().resource_path]:sources123[path]=FileAccess.get_sha256(path)
	for path in sources123:
		if str(sources123[path]).is_empty():return false
	return failures123.is_empty()

func catalogue_construction123(state)->void:
	var reaches:Dictionary={247.0:true}
	for item in state.items:
		if str(item.get("slot",""))=="lance":reaches[float(item.get("stats",{}).get("reach",247.0))]=true
	var lengths=reaches.keys();lengths.sort()
	check123(lengths.size()>1,"Catalogue lacks distinct lance lengths")
	var base_stats:Dictionary=state.player_stats()
	for length in lengths:
		var stats=base_stats.duplicate(true);stats.reach=length
		var model=Model123.new("arena",stats,stats,123878)
		var sides=[]
		for fighter in model.fighters:
			var angle=elevation123(fighter)
			check123(absf(angle+.08)<.000001,"Catalogue constructor does not use common physical neutral angle")
			check123(fighter.prev_tip.distance_to(Model123.tip_position(fighter))<.001,"Constructor collision history has a phantom spear sweep")
			sides.append({"direction":fighter.direction,"aim":fighter.aim,"physical_elevation":angle})
		construction123.append({"reach":length,"sides":sides})

func input123(point:Vector2,kind:String="motion",pressed:bool=false)->void:
	var event
	if kind=="motion":
		var motion=InputEventMouseMotion.new();motion.relative=Vector2(0,2);event=motion
	else:
		var button=InputEventMouseButton.new();button.button_index=MOUSE_BUTTON_LEFT;button.pressed=pressed
		button.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;event=button
	event.position=root.get_final_transform()*point
	Input.parse_input_event(event);Input.flush_buffered_events()

func elevation123(fighter:Dictionary)->float:
	var projected:Vector2=Model123.lance_projected_vector120(fighter,Model123.lance_angle(fighter))
	var depth:float=-2.0*float(fighter.lane_y)/Model123.lance_input_length122(fighter)
	return atan2(projected.y-depth*projected.x,projected.x)

func snapshot123(battle,label:String)->void:
	if rows123.size()>=32:check123(false,"Bounded observation exceeded");return
	var model:JoustMatch=battle.match_model
	var riders=[]
	for f in model.fighters:riders.append({"aim":f.aim,"physical_elevation":elevation123(f),"speed":f.speed,"head":Model123.head_position(f),"tip":Model123.tip_position(f),"unseated":f.get("unseated",false),"ko":f.ko})
	rows123.append({"label":label,"time":model.time_elapsed,"phase":model.phase,"pointer_aim":battle.pointer_aim,
		"height_valid":battle.pointer_height_valid120,"height":battle.pointer_height120,"revision":battle.aim_revision,
		"riders":riders})

func shot123(label:String)->void:
	if pictures123.size()>=5:check123(false,"Screenshot bound exceeded");return
	await process_frame;await RenderingServer.frame_post_draw
	var picture=root.get_texture().get_image()
	check123(picture!=null and picture.get_width()>=640,"GPU produced no viewport image")
	if picture==null:return
	var path=folder123+"/"+label+".png"
	check123(picture.save_png(path)==OK,"Cannot save background screenshot")
	pictures123.append({"path":path,"sha256":FileAccess.get_sha256(path),"size":[picture.get_width(),picture.get_height()]})

func constructor_check123(battle,label:String)->void:
	check123(battle.get_script().resource_path=="res://scripts/battle.gd","Main did not construct current production Battle")
	check123(battle.match_model.get_script().resource_path=="res://scripts/core/joust_match.gd","Battle did not construct current production Model")
	check123(battle.has_method("_initialize_pointer_aim123"),"Production idle initializer API is absent")
	check123(not battle.pointer_height_valid120,"New Battle fabricated a valid pointer")
	check123(absf(float(battle.pointer_aim)-float(battle.match_model.fighters[0].aim))<.000001,"Battle constructor left stale idle aim")
	for fighter in battle.match_model.fighters:
		check123(absf(elevation123(fighter)+.08)<.000001,"Actual constructor physical neutral angle differs")
	observed_battles123.append(weakref(battle))
	snapshot123(battle,label)

func ready123(battle,label:String)->bool:
	if root.focus_exited.is_connected(battle._on_focus_lost):root.focus_exited.disconnect(battle._on_focus_lost)
	var deadline=Time.get_ticks_msec()+20000
	while not battle.presentation_ready and Time.get_ticks_msec()<deadline:await process_frame
	check123(battle.presentation_ready,"Actual staged Battle did not finish presentation")
	if not battle.presentation_ready:return false
	if battle.paused:battle._toggle_pause()
	deadline=Time.get_ticks_msec()+20000
	while battle.match_model.phase=="ready" and Time.get_ticks_msec()<deadline:await process_frame
	check123(battle.match_model.phase=="charge","Natural countdown failed to enter charge")
	check123(not battle.pointer_height_valid120,"Idle countdown invented pointer input")

	check123(absf(float(battle.pointer_aim)-float(battle.match_model.fighters[0].aim))<.00001,"Idle actual controls overwrote neutral command")
	check123(absf(elevation123(battle.match_model.fighters[0])+.08)<.04,"Idle actual shaft drifted from neutral after preparation")
	for fighter in battle.match_model.fighters:check123(not bool(fighter.ko) and not bool(fighter.get("unseated",false)),"Unhit rider left support during preparation")
	battle.set_process(false);battle.set_physics_process(false)
	for rider in battle.riders:rider.set_process(false)
	battle._update_views();battle._update_camera(.016,Time.get_ticks_msec())
	snapshot123(battle,label)
	return failures123.is_empty()

func ride123(battle,ticks:int,height:float,revision:int,label:String)->Dictionary:
	var fighter:Dictionary=battle.match_model.fighters[0]
	var start_speed=float(fighter.speed);var peak_speed=start_speed;var peak_slew=0.0
	var limit=2.2*Model123.Condition.agility(fighter.stats)*float(fighter.stats.get("lance_handling",1.0))
	for tick in range(ticks):
		if tick==60:battle.camera.zoom=Vector2.ONE*1.5;battle.camera.position+=Vector2(35,12)
		if tick==140:battle.camera.zoom=Vector2.ONE*.8
		var before=float(fighter.aim)
		battle._physics_process(DT123)
		peak_slew=maxf(peak_slew,absf(float(fighter.aim)-before)/DT123)
		peak_speed=maxf(peak_speed,float(fighter.speed))
		check123(absf(float(battle.pointer_height120)-height)<.001,"Camera or riding changed selected world height")
		check123(battle.aim_revision==revision,"Height carry manufactured a pointer revision")

		check123(peak_slew<=limit+.001,"Actual held-height input bypassed finite lance movement")
		if tick%30==0:
			battle._update_views()
			for view in battle.riders:view._process(DT123)
			await process_frame
		if not failures123.is_empty():break
	snapshot123(battle,label)
	return {"label":label,"steps":ticks,"start_speed":start_speed,"peak_speed":peak_speed,"end_speed":float(fighter.speed),"peak_aim_slew":peak_slew,"limit":limit}

func finish123()->void:
	if is_instance_valid(main123):
		main123._close_battle()
		main123.set_meta("qa_shutdown_started",true)
		if main123.sounds:main123.sounds.set_enabled(false);main123.sounds.stop_all()
		main123.queue_free()
	await process_frame;await process_frame
	var weak_closed=true
	for ref in observed_battles123:
		weak_closed=weak_closed and ref.get_ref()==null
		check123(ref.get_ref()==null,"Battle survived normal Main close/replay")
	var released_count=observed_battles123.size()
	observed_battles123.clear();main123=null
	var orphan_after=int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check123(orphan_after<=orphan_before123,"Production close left new orphan Nodes")
	for path in sources123:check123(FileAccess.get_sha256(str(path))==str(sources123[path]),"Production source changed during actual scene validation")
	var state=root.get_node("GameState")
	check123(str(state.save_path).begins_with(folder123+"/qa_"),"QA save left diagnostic folder")
	var report={"complete":true,"passed":failures123.is_empty(),"failures":failures123,"checks":checks123,"states":rows123,"pictures":pictures123,"saves":saves123,
		"sources":sources123,"source_hashes_are_observed_not_release_pins":true,"observed_battles":released_count,"catalogue_construction":construction123,
		"cleanup":{"orphan_nodes_before":orphan_before123,"orphan_nodes_after":orphan_after,"weak_battle_references_released":weak_closed,"quit_deferred_until_caller_unwinds":true},
		"scope":"Actual production Main/Battle, natural countdown and replay; engine-injected mouse controls in isolated GPU, finite 120Hz actual Battle physics with automatic callbacks suspended for bounded input replay. Explicit valid-pointer helper call checks its guard without authoring a pose. Catalogue constructor rows are mappings, not played matches. No historical source pins or logs, OS input, human play, whole-match fairness or frame-rate claim.",
		"factory_proof":"Actual unmodified production Main scene, Battle and Model resource paths; no candidate graph or source-text behavior assertion.",
		"rendering":{"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"screenshots_are_visual_review_evidence":true}}
	var file=FileAccess.open(folder123+"/report.json",FileAccess.WRITE)
	if file==null:push_error("INITIAL_REGRESSION123 cannot write report");quit(2);return
	file.store_string(JSON.stringify(report,"\t"));file.close()
	print("INITIAL_REGRESSION123 passed=",failures123.is_empty()," battles=",released_count," checks=",checks123)
	call_deferred("quit_after_unwind123",0 if failures123.is_empty() else 1)

func quit_after_unwind123(code:int)->void:
	# Let run/finish release local WeakRef, Dictionary and scene references first.
	await process_frame;await process_frame
	quit(code)

func run()->void:
	var values=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):values.append(arg.trim_prefix("--folder=").replace("\\","/"))
	if values.size()!=1:quit(2);return
	folder123=str(values[0])
	var state=root.get_node_or_null("GameState")
	if not folder123.is_absolute_path() or folder123!=folder123.simplify_path() or DirAccess.dir_exists_absolute(folder123) or DisplayServer.get_name()=="headless" or state==null or not str(state.save_path).contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args() or not verify123():
		push_error("INITIAL_REGRESSION123 requires production factories, isolated GPU, memory protection, QA profile and fresh absolute output folder");quit(2);return
	if DirAccess.make_dir_recursive_absolute(folder123)!=OK:quit(2);return
	saves123={"incoming_qa":state.save_path,"test_save":folder123+"/qa_profile.json"}
	state.save_path=folder123+"/qa_profile.json";state.backup_path=folder123+"/qa_backup.json";state.load_profile()
	state.profile.settings.mouse_only=true;state.profile.settings.free_difficulty=0
	AudioServer.set_bus_mute(0,true);root.size=Vector2i(1280,720)
	orphan_before123=int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	catalogue_construction123(state)
	main123=load("res://scenes/main.tscn").instantiate();main123.smoke_mode=false
	root.add_child(main123);current_scene=main123;main123.set_process(false)
	for frame in range(12):await process_frame
	main123._start_match("arena",false)
	var b=main123.battle
	constructor_check123(b,"first_constructor")
	var first_ready:bool=await ready123(b,"first_charge_idle")
	if not first_ready:await finish123();return
	await shot123("idle_neutral")
	var fighter:Dictionary=b.match_model.fighters[0]
	var requested:Vector2=b.get_canvas_transform()*(Model123.hand_position(fighter)+Vector2(160,-30)+b.world.position)
	var safe:Rect2=b.combat_safe_rect().grow(-12)
	var point:Vector2=requested.clamp(safe.position,safe.end-Vector2.ONE)
	check123(b.combat_safe_rect().has_point(point) and not b._pointer_over_hud(point),"Pointer fixture is not actually accessible")
	var expected_height=(b.get_canvas_transform().affine_inverse()*point-b.world.position).y
	input123(point);await process_frame
	check123(b.pointer_height_valid120,"Actual engine pointer event did not select a world height")
	check123(absf(float(b.pointer_height120)-expected_height)<.001,"Actual canvas inverse selected wrong height")
	var height=float(b.pointer_height120);var revision=int(b.aim_revision)
	var selected_aim=float(b.pointer_aim)
	# Exercise the real guard, not source-string matching or a duplicate helper.
	if b.has_method("_initialize_pointer_aim123"):b.call("_initialize_pointer_aim123")
	check123(float(b.pointer_aim)==selected_aim and float(b.pointer_height120)==height and b.aim_revision==revision,"Initializer overwrote an established pointer")
	rows123.append({"label":"pointer_selection","requested":requested,"effective":point,"clamped":requested!=point,"expected_world_height":expected_height,"actual_world_height":height})
	input123(point,"button",true);await process_frame
	check123(b.mouse_held,"Actual left press did not reach Battle")
	var acceleration:Dictionary=await ride123(b,240,height,revision,"accelerating")
	input123(point,"button",false);await process_frame
	check123(not b.mouse_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),"Actual left release did not clear urging")
	var coast:Dictionary=await ride123(b,180,height,revision,"coasting")
	check123(float(acceleration.end_speed)>float(acceleration.start_speed)+20.0,"Held left did not accelerate actual horse")
	check123(float(coast.end_speed)<float(coast.start_speed)-10.0,"Released left did not slow actual horse")
	rows123.append({"label":"speed_and_finite_input","accelerating":acceleration,"coasting":coast})
	b._update_camera(1.0,Time.get_ticks_msec());await process_frame
	input123(Vector2(60,60));await process_frame
	check123(absf(float(b.pointer_height120)-height)<.001 and b.aim_revision==revision,"HUD-covered pointer replaced valid aim")

	b._toggle_pause()
	var old_x=float(fighter.x);var old_aim=float(fighter.aim)
	input123(point+Vector2(0,24));await process_frame;b._physics_process(.1)
	check123(b.paused and is_equal_approx(float(fighter.x),old_x) and is_equal_approx(float(fighter.aim),old_aim),"Paused input advanced rider")
	check123(absf(float(b.pointer_height120)-height)<.001 and b.aim_revision==revision,"Paused pointer replaced chosen height")
	await shot123("paused_input_preserved")
	b._toggle_pause();b._physics_process(DT123)
	check123(not b.paused and not paused and b.pointer_height_valid120,"Resume lost selected aim state")
	check123(absf(float(b.pointer_height120)-height)<.001,"Resume reset to default aim")
	snapshot123(b,"resumed")
	var old_ref=weakref(b)
	# Invoke the exact production replay signal that the pause UI emits.
	b.replay_requested.emit()
	var next=main123.battle
	check123(next!=b,"Actual replay retained old Battle")
	constructor_check123(next,"replay_constructor")
	await process_frame;await process_frame
	check123(old_ref.get_ref()==null,"Old Battle remained after actual replay")
	var replay_ready:bool=await ready123(next,"replay_charge_idle")
	if not replay_ready:await finish123();return
	await shot123("replay_idle_neutral")
	check123(observed_battles123.size()==2,"Expected exactly two actual Battle constructions")
	await finish123()
