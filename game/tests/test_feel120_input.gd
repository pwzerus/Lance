extends SceneTree
## Real Main / Battle input path, isolated renderer and QA save. No OS input.
const Model=preload("res://scripts/core/joust_match.gd")
var failures=[]
var folder=""
var main
func check(value:bool,reason:String)->void:
	if not value and reason not in failures:failures.append(reason)
func _initialize()->void:call_deferred("run")
func shot(label:String)->void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/"+label+".png")
func button(node:Node,caption:String):
	if node is Button and node.text==caption:return node
	for child in node.get_children():
		var found=button(child,caption)
		if found!=null:return found
	return null
func aim(battle,point:Vector2)->void:
	var event=InputEventMouseMotion.new();event.position=root.get_final_transform()*point;event.relative=Vector2(0,2)
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	var state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not "qa_" in state.save_path or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json";state.backup_path=folder+"/qa_backup.json";state.load_profile()
	AudioServer.set_bus_mute(0,true);root.size=Vector2i(1280,720)
	main=load("res://scenes/main.tscn").instantiate();main.smoke_mode=false;root.add_child(main);current_scene=main;main.set_process(false)
	for frame in range(12):await process_frame
	main.show_match_setup()
	for frame in range(8):await process_frame
	await shot("setup_novice")
	for tier in range(4):
		var selector=button(main.screen,main.FreeDuel120.NAMES[tier])
		check(selector!=null,"Difficulty selector absent")
		if selector==null:continue
		selector.pressed.emit()
		await process_frame
		check(main.FreeDuel120.difficulty(state.profile)==tier,"Actual UI failed to change difficulty")
		var saved=state._read_save(state.save_path)
		check(not saved.is_empty() and main.FreeDuel120.difficulty(saved)==tier,"Difficulty not persisted by UI")
	await shot("setup_advanced")
	state.set_setting("free_difficulty",0)
	main._start_match("arena",true)
	var b=main.battle
	if root.focus_exited.is_connected(b._on_focus_lost):root.focus_exited.disconnect(b._on_focus_lost)
	while not b.presentation_ready:await process_frame
	if b.paused:b._toggle_pause()
	var ready_limit=Time.get_ticks_msec()+12000
	while b.match_model.phase=="ready" and Time.get_ticks_msec()<ready_limit:await process_frame
	check(b.match_model.phase=="charge","Natural countdown did not enter charge")
	b.set_process(false);b.set_physics_process(false)
	for view in b.riders:view.set_process(false)
	# Advance real countdown and ride only the safe approach, no hit forcing.
	b._update_views();b._update_camera(.016,Time.get_ticks_msec())
	await process_frame
	var f:Dictionary=b.match_model.fighters[0]
	var chosen=Model.hand_position(f)+Vector2(150,-25)
	var screen_point=b.get_canvas_transform()*(chosen+b.world.position)
	screen_point.x=clampf(screen_point.x,100,1340)
	check(b.combat_safe_rect().has_point(screen_point),"Input fixture selected a HUD-covered point")
	aim(b,screen_point)
	await process_frame
	check(b.pointer_height_valid120,"Real pointer event did not select height")
	var height=b.pointer_height120
	check(absf(height-chosen.y)<.001,"Canvas inverse selected wrong world height")
	var revision=b.aim_revision;var peak_rate=0.0;var aim_before=f.aim
	b.mouse_held=true
	for tick in range(300):
		if tick==60:b.camera.zoom=Vector2.ONE*1.5;b.camera.position+=Vector2(35,12)
		if tick==180:b.camera.zoom=Vector2.ONE*.8
		var old=float(f.aim)
		b._physics_process(1.0/120.0)
		peak_rate=maxf(peak_rate,absf(float(f.aim)-old)*120)
		check(is_equal_approx(height,b.pointer_height120),"Camera or own motion changed selected world height")
		if tick%30==0:
			b._update_views()
			for view in b.riders:view._process(1.0/120.0)
			await process_frame
	check(b.aim_revision==revision,"Automatic height carry manufactured pointer movement")
	var rate_limit=2.2*Model.Condition.agility(f.stats)*float(f.stats.get("lance_handling",1.0))
	check(peak_rate<=rate_limit+.001,"Held-height carry bypassed equipment's finite lance movement")
	check(absf(float(f.aim)-aim_before)>.001,"Own hand movement was not compensated")
	# A moving target cannot auto-lock the chosen aim height.
	b.match_model.fighters[1].lane_y+=9.0
	b._physics_process(1.0/120.0)
	check(is_equal_approx(height,b.pointer_height120),"Chosen height follows the opponent automatically")
	var old_x=float(f.x);var old_aim=float(f.aim)
	b._toggle_pause()
	aim(b,screen_point+Vector2(0,24));await process_frame;b._physics_process(.1)
	check(b.paused and is_equal_approx(float(f.x),old_x) and is_equal_approx(float(f.aim),old_aim),"Paused input moved the fighter")
	check(is_equal_approx(height,b.pointer_height120),"Paused pointer changed the chosen height")
	await shot("paused")
	b._toggle_pause()
	check(not b.paused and not paused,"Resume did not restore play")
	b._update_views();b._update_camera(.016,Time.get_ticks_msec());await process_frame
	await shot("height_carry")
	main._close_battle()
	await create_timer(.15,true,false,true).timeout
	main.show_match_setup();await process_frame
	check(main.FreeDuel120.difficulty(state.profile)==0,"Returning from practice changed free difficulty")
	var report={"passed":failures.is_empty(),"failures":failures,"peak_aim_rate":peak_rate,"rate_limit":rate_limit,"selected_height":height,"scope":"Real UI signals + Input.parse_input_event on isolated GPU; finite held-world-height aiming, camera, pause and QA save. Not OS/human input."}
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	main.set_meta("qa_shutdown_started",true);main.sounds.set_enabled(false);main.sounds.stop_all();main.queue_free()
	await process_frame;await process_frame
	quit(0 if failures.is_empty() else 1)
