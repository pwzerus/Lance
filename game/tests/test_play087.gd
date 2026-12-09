extends "test_live084.gd"
## Normal Main including results, rewards, saves and replay buttons. Only the
## actual Battle autoplay input is substituted for a person; rules stay live.
var failures=[]
func check(ok:bool,why:String)->void:
	if not ok and why not in failures:failures.append(why)
func find_replay(node:Node)->Button:
	if node is Button and node.text.begins_with("再次对冲"):return node
	for child in node.get_children():
		var found=find_replay(child)
		if found:return found
	return null
func click(button:Button)->void:
	var e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;e.position=button.get_global_rect().get_center()
	root.push_input(e,true);e=e.duplicate();e.pressed=false;root.push_input(e,true)
func prepare(battle,seed_value:int)->void:
	battle.autoplay=true
	battle.match_model.rng.seed=seed_value
	battle.ai_rng.seed=seed_value+431
	if root.focus_exited.is_connected(battle._on_focus_lost):root.focus_exited.disconnect(battle._on_focus_lost)
func stats(values:Array)->Dictionary:
	# Preserve the old summary contract; exact >16.7ms is not recoverable from
	# its P95 or >33ms count. This extra scan runs after the timed loop.
	var result=super.stats(values)
	if not result.is_empty():
		var over_16_7=0
		for value in values:
			if float(value)>16.7:over_16_7+=1
		result.over_16_7ms=over_16_7
	return result
func harness_sources122()->Dictionary:
	var paths={"Start-MemoryBound.ps1":ProjectSettings.globalize_path("res://../Start-MemoryBound.ps1"),"game/tests/run_phys115.ps1":"res://tests/run_phys115.ps1"}
	# The package contains gameplay assets only. The protected wrapper supplies
	# the absolute external QA driver; its checkout owns both executed scripts.
	var arguments := OS.get_cmdline_args()
	var driver_index := arguments.find("--script")+1
	if driver_index>0 and driver_index<arguments.size():
		var driver := arguments[driver_index].replace("\\","/")
		if driver.is_absolute_path() and FileAccess.file_exists(driver):
			var tests_dir := driver.get_base_dir()
			paths["Start-MemoryBound.ps1"]=tests_dir.get_base_dir().get_base_dir().path_join("Start-MemoryBound.ps1")
			paths["game/tests/run_phys115.ps1"]=tests_dir.path_join("run_phys115.ps1")
	var sources={}
	for path in paths:sources[path]=FileAccess.get_sha256(paths[path]) if FileAccess.file_exists(paths[path]) else ""
	return sources
func progress_state122(enabled:bool,start:int,battle)->Dictionary:
	return {"enforced":enabled,"no_progress_limit_seconds":20.0,"no_result_limit_seconds":180.0,
		"started_usec":start,"last_progress_usec":start,"last_result_usec":start,
		"battle_id":battle.get_instance_id(),"model_time":battle.match_model.time_elapsed,
		"phase":str(battle.match_model.phase),"pass":battle.match_model.pass_number,"result_visible":false,"last_result_battle":-1,
		"maximum_no_progress_seconds":0.0,"maximum_no_result_seconds":0.0,"result_intervals_seconds":[],
		"no_progress_seconds":0.0,"no_result_seconds":0.0,"stop_reason":"","heartbeat_count":0,"heartbeat_write_usec":0}
func observe_progress122(progress:Dictionary,battle,result_visible:bool,now:int)->void:
	var model=battle.match_model
	var battle_id=battle.get_instance_id()
	var idle=(now-int(progress.last_progress_usec))/1000000.0
	var without_result=(now-int(progress.last_result_usec))/1000000.0
	progress.maximum_no_progress_seconds=maxf(float(progress.maximum_no_progress_seconds),idle)
	progress.maximum_no_result_seconds=maxf(float(progress.maximum_no_result_seconds),without_result)
	# Judge the elapsed gap before a newly arrived frame can reset its clock.
	# A long stalled frame is still a stall even when that frame resumes motion.
	if bool(progress.enforced) and idle>=20.0:progress.stop_reason="No model/phase/pass/Battle/result progress for at least 20 wall seconds"
	elif bool(progress.enforced) and without_result>=180.0:progress.stop_reason="No new actual result for at least 180 wall seconds"
	var advanced=battle_id!=int(progress.battle_id) or float(model.time_elapsed)>float(progress.model_time)+.000001 or str(model.phase)!=str(progress.phase) or int(model.pass_number)!=int(progress["pass"]) or result_visible!=bool(progress.result_visible)
	if advanced:progress.last_progress_usec=now
	if result_visible and battle_id!=int(progress.last_result_battle):
		progress.result_intervals_seconds.append(without_result) # First entry starts at the measured run's beginning.
		progress.last_result_usec=now;progress.last_result_battle=battle_id
	progress.battle_id=battle_id;progress.model_time=model.time_elapsed
	progress.phase=str(model.phase);progress["pass"]=model.pass_number;progress.result_visible=result_visible
	progress.no_progress_seconds=(now-int(progress.last_progress_usec))/1000000.0
	progress.no_result_seconds=(now-int(progress.last_result_usec))/1000000.0
func write_heartbeat122(folder:String,progress:Dictionary,elapsed:float)->bool:
	var began=Time.get_ticks_usec()
	var heartbeat={"partial":true,"long_qa_completed":false,"sequence":int(progress.heartbeat_count)+1,"engine_pid":OS.get_process_id(),"elapsed_wall_seconds":elapsed,
		"results_observed":progress.result_intervals_seconds.size(),"progress":progress.duplicate(true),"failures":failures.duplicate()}
	var file=FileAccess.open(folder+"/heartbeat.json",FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(heartbeat,"\t"));var error=file.get_error();file.close()
	if error!=OK:return false
	# Keep each minute and final observation, not just the overwritten latest
	# heartbeat. The folder is isolated/new; append failures fail this QA run.
	var history_path=folder+"/heartbeats.ndjson"
	var history=FileAccess.open(history_path,FileAccess.READ_WRITE if FileAccess.file_exists(history_path) else FileAccess.WRITE)
	if history==null:return false
	history.seek_end();history.store_line(JSON.stringify(heartbeat));error=history.get_error();history.close()
	progress.heartbeat_count+=1;progress.heartbeat_write_usec+=Time.get_ticks_usec()-began
	return error==OK
func run()->void:
	var folder="";var seconds=420.0;var mode="arena";var difficulty=1;var free_tier=0;var kit="starter";var blood=false
	var arguments=OS.get_cmdline_user_args()
	var ride_probe=null
	if "--ride-probe127" in arguments:
		ride_probe=preload("ride_probe127.gd").new()
	var long_qa122="--long-qa122" in arguments
	var duration_arguments:Array[String]=[]
	for a in arguments:
		if a.begins_with("--folder="):folder=a.trim_prefix("--folder=")
		if a=="--seconds" or a.begins_with("--seconds="):duration_arguments.append(a)
		if a.begins_with("--seconds="):seconds=clampf(float(a.trim_prefix("--seconds=")),60,1800 if long_qa122 else 480)
		if a.begins_with("--mode="):mode=a.trim_prefix("--mode=")
		if a.begins_with("--difficulty="):difficulty=clampi(int(a.trim_prefix("--difficulty=")),0,2)
		if a.begins_with("--free-tier="):free_tier=clampi(int(a.trim_prefix("--free-tier=")),0,3)
		if a.begins_with("--kit="):kit=a.trim_prefix("--kit=")
		if a=="--blood":blood=true
	if long_qa122:
		if OS.get_environment("GALUMU_LONG_QA122")!="1" or arguments.count("--long-qa122")!=1 or arguments.count("--test-profile")!=1 or duration_arguments!=["--seconds=1800"]:
			quit(2);return
	elif OS.get_environment("GALUMU_LONG_QA122")=="1":
		quit(2);return
	var state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or DisplayServer.get_name()=="headless" or mode not in ["arena","war"] or kit not in ["starter","heavy","steady","french_light","italian_plate","english_late"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	var harness_start122=harness_sources122()
	if long_qa122:
		for path in harness_start122:check(not str(harness_start122[path]).is_empty(),"Missing QA harness source "+path)
	state.save_path=folder+"/qa_profile.json";state.backup_path=folder+"/qa_backup.json";state.load_profile()
	state.profile.settings.sound=true;state.profile.settings.blood=blood;state.profile.settings.difficulty=difficulty
	# FEEL-120: the legacy campaign column is not the free-duel selection.
	state.profile.settings.free_difficulty=free_tier
	state.profile.settings.slow_motion=not "--no-slow" in OS.get_cmdline_user_args()
	state.profile.settings.shake=not "--no-shake" in OS.get_cmdline_user_args()
	AudioServer.set_bus_mute(0,true)
	if kit=="heavy":
		state.profile.renown=60;state.profile.region=2
		state.profile.equipped.merge({"armor":"de_armor_5","helmet":"de_helmet_5","shield":"de_shield_5","lance":"de_lance_stout_5","horse":"horse_courser","caparison":"caparison_velvet","crest":"crest_bend"},true)
	elif kit=="steady":
		state.profile.renown=32;state.profile.equipped.horse="horse_steady"
		state.profile.equipped.armor="eng_armor_2";state.profile.equipped.helmet="eng_helmet_2";state.profile.equipped.caparison="caparison_wool"
	elif kit=="french_light":
		state.profile.renown=16;state.profile.region=1
		state.profile.equipped.merge({"armor":"fr_armor_1","helmet":"fr_helmet_1","shield":"fr_shield_1","lance":"fr_lance_long_1","horse":"horse_cob","caparison":"caparison_linen"},true)
	elif kit=="italian_plate":
		state.profile.renown=60;state.profile.region=3
		state.profile.equipped.merge({"armor":"it_armor_5","helmet":"it_helmet_5","shield":"it_shield_5","lance":"it_lance_long_5","horse":"horse_courser","caparison":"caparison_velvet"},true)
	elif kit=="english_late":
		state.profile.renown=60;state.profile.region=0
		state.profile.equipped.merge({"armor":"eng_armor_5","helmet":"eng_helmet_5","shield":"eng_shield_5","lance":"eng_lance_stout_5","horse":"horse_grey","caparison":"caparison_wool"},true)
	if ride_probe:ride_probe.equip(state,kit,0)
	for id in state.profile.equipped.values():
		check(not load("res://scripts/core/catalogue.gd").find(state.items,id).is_empty(),"Unknown test loadout item "+str(id))
		if id not in state.profile.owned:state.profile.owned.append(id)
	if not failures.is_empty():print(failures);quit(2);return
	root.size=Vector2i(1280,720)
	if "--fullscreen" in OS.get_cmdline_user_args():DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	var main=load("res://scenes/main.tscn").instantiate();root.add_child(main);current_scene=main
	# Wall-clock warmup is explicit; the boot frame cannot consume a timer.
	var warm=Time.get_ticks_usec()
	while Time.get_ticks_usec()-warm<2000000:await process_frame
	main._start_match(mode,false);prepare(main.battle,87000)
	var equipped=state.profile.equipped.duplicate(true)
	var start=Time.get_ticks_usec();var previous=start;var next_sample=0.0;var last_result=-1;var result_at=-1.0
	var frame_ms:Array[float]=[];var by_phase={};var by_activity122={};var rows=[];var samples=[]
	var replay_interval122=false
	var progress122=progress_state122(long_qa122,start,main.battle)
	var next_heartbeat122=60.0
	while (Time.get_ticks_usec()-start)/1000000.0<seconds:
		await process_frame
		var now=Time.get_ticks_usec();var elapsed=(now-start)/1000000.0;var ms=(now-previous)/1000.0;previous=now
		frame_ms.append(ms)
		var b=main.battle
		if ride_probe:ride_probe.observe(b,root)
		observe_progress122(progress122,b,main.result_visible,now)
		if long_qa122 and elapsed>=next_heartbeat122:
			if not write_heartbeat122(folder,progress122,elapsed):
				progress122.stop_reason="Could not write the long-QA heartbeat"
			next_heartbeat122=elapsed+60.0
		if long_qa122 and not str(progress122.stop_reason).is_empty():
			check(false,str(progress122.stop_reason))
			break
		var phase="result" if main.result_visible else str(b.match_model.phase)
		if b.exchange_state.get("impact_active",false) and not main.result_visible:phase="contact"
		if not by_phase.has(phase):by_phase[phase]=[]
		by_phase[phase].append(ms)
		var unseated122=false
		for fighter in b.match_model.fighters:
			unseated122=unseated122 or bool(fighter.get("unseated",false))
			for key in ["x","speed","hp","stamina","arm","aim","guard","lean"]:check(is_finite(float(fighter[key])),"Nonfinite fighter "+key)
			check(float(fighter.stamina)>=0 and float(fighter.stamina)<=100,"Horse stamina escaped its bounds")
			check(mode!="arena" or not fighter.dead,"Arena produced a death")
		var activity122="mounted_other"
		if replay_interval122:activity122="replay_transition"
		elif main.result_visible:activity122="result_menu"
		elif unseated122:activity122="unseated"
		elif phase=="contact":activity122="mounted_contact"
		elif phase=="charge":activity122="mounted_charge"
		replay_interval122=false
		if not by_activity122.has(activity122):by_activity122[activity122]=[]
		by_activity122[activity122].append(ms)
		if main.result_visible and last_result!=b.get_instance_id():
			last_result=b.get_instance_id();result_at=elapsed
			rows.append({"seed":87000+(rows.size()*97),"seconds":elapsed,"result":main.pending_result.duplicate(true),"hits":b.exchange_log.duplicate(true),"coins":state.profile.coins,"renown":state.profile.renown,"profile_matches":state.profile.matches,"save_pending":state.profile_save_pending,"bus_count":AudioServer.bus_count})
			check(state.profile.matches==rows.size(),"Duplicate or missing match reward")
			check(not state.profile_save_pending,"Normal match reward was not persisted")
			check(AudioServer.bus_count==5,"Replay created extra audio buses")
			check(find_replay(main.screen)!=null,"Visible result lacks replay button")
		if main.result_visible and elapsed-result_at>=1.3:
			var old=b
			if ride_probe:
				rows[-1]["horse127"]=ride_probe.horse
				ride_probe.equip(state,kit,rows.size())
			var button=find_replay(main.screen)
			if button:click(button)
			check(main.battle!=old,"Replay click did not create the next match")
			if main.battle==old:break
			prepare(main.battle,87000+(rows.size()*97))
			replay_interval122=true
			check(not main.result_visible,"Replay retained the result overlay")
		if elapsed>=next_sample:
			next_sample+=1
			samples.append({"seconds":elapsed,"phase":phase,"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"fps":Engine.get_frames_per_second(),"matches":state.profile.matches})
	var measured_seconds122=(Time.get_ticks_usec()-start)/1000000.0
	var summaries={}
	for phase in by_phase:summaries[phase]=stats(by_phase[phase])
	var activities122={}
	for activity in by_activity122:activities122[activity]=stats(by_activity122[activity])
	check(rows.size()>0,"No complete result was reached")
	var saved=state._read_save(state.save_path)
	check(not saved.is_empty() and saved.matches==state.profile.matches and saved.coins==state.profile.coins,"Actual disk progress differs from current rewards")
	if long_qa122:check(measured_seconds122>=1800.0,"Long QA did not complete 1800 seconds in this process")
	if long_qa122:
		check(write_heartbeat122(folder,progress122,measured_seconds122),"Could not write the final long-QA heartbeat")
	var output={"passed":failures.is_empty(),"failures":failures,"mode":mode,"difficulty":difficulty,"free_difficulty":free_tier,"kit":kit,"blood":blood,"wall_seconds":measured_seconds122,"requested_seconds":seconds,"long_qa122":long_qa122,"engine_pid":OS.get_process_id(),"version":ProjectSettings.get_setting("application/config/version"),"executable":OS.get_executable_path(),"equipped":equipped,"matches":rows,"samples":samples,"all_frames":stats(frame_ms),"phases":summaries,"scope":"Actual Main/Battle GPU and normal result/reward/persistence path; production autoplay, varied seeded match/AI, viewport replay clicks, audio mixed but hardware-facing Master muted. No injected damage or OS input; not human win rates."}
	output.long_qa_schema="longqa122_v2"
	output.activities=activities122
	if ride_probe:
		output.gait127=ride_probe.bins
		output.mouse_samples127=ride_probe.samples
	output.harness_sha256_start=harness_start122
	output.harness_sha256_end=harness_sources122()
	check(output.harness_sha256_start==output.harness_sha256_end,"QA harness source changed during the run")
	output.passed=failures.is_empty()
	output.timing_contract={"clock":"wall-clock intervals between process_frame observations; independent of gameplay time scale",
		"percentile":"sorted[floor((frames-1)*p)]","over_16_7ms":"strictly greater than 16.7 wall milliseconds",
		"activity_partition":"replay_transition takes priority; then visible result_menu; then any actual fighter.unseated; then mounted_contact, mounted_charge, mounted_other",
		"replay_transition":"first measured interval after actual replay click, including synchronous creation work; not an isolated profiler span",
		"startup_excluded":"two-second menu warmup and first _start_match complete before the measured loop",
		"ended_is_not_fall":true,"raw_frame_arrays_saved":false}
	output.progress_monitor=progress122.duplicate(true)
	output.progress_monitor.interval_note="First result interval starts at run start; later intervals are between distinct Battle results. Thresholds only enforce the explicit long path. A fully blocked engine thread cannot write a heartbeat or self-check; the external protected timeout still applies."
	output.settings=state.profile.settings.duplicate(true)
	# ViewportTexture.get_size includes the canvas stretch transform in 4.5.1;
	# it is not the pixel size returned by a rendered image readback. Keep both
	# meanings distinct, and perform optional capture only AFTER frame timing.
	output.window={"mode":DisplayServer.window_get_mode(),"size":str(DisplayServer.window_get_size()),"texture_reported_size":str(root.get_texture().get_size())}
	if "--capture-render" in OS.get_cmdline_user_args() and str(progress122.stop_reason).is_empty():
		await RenderingServer.frame_post_draw
		var final_picture=root.get_texture().get_image()
		output.window.image_size=str(final_picture.get_size())
		check(final_picture.save_png(folder+"/after_timing.png")==OK,"Could not save post-timing render evidence")
		output.passed=failures.is_empty()
	output.long_qa_completed=long_qa122 and measured_seconds122>=1800.0 and failures.is_empty()
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(output,"\t"))
	print("PLAY087 results=",rows.size()," failures=",failures)
	if long_qa122 and not str(progress122.stop_reason).is_empty():
		# This is QA cleanup, not a fabricated game outcome or an OS kill.
		# Avoid a save-confirmation modal keeping an already failed run alive.
		main.set_meta("qa_shutdown_started",true)
		if main.sounds:
			main.sounds.set_enabled(false);main.sounds.stop_all()
		main._close_battle()
		await process_frame
		await process_frame
		main.queue_free()
		await process_frame
		quit(1)
	else:main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
