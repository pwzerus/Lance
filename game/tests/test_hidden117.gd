extends SceneTree
## A/B the same paused Battle on the isolated QA desktop. No OS input.
var failures=[]
func _initialize() -> void:call_deferred("run")
func wait_seconds(seconds:float) -> void:
	var end=Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<end:await process_frame
func run() -> void:
	var folder="";var path="";var heavy=false;var helmet_off=false;var seconds=85.0
	for arg in OS.get_cmdline_user_args():
		if arg=="--heavy":heavy=true
		if arg=="--helmet-off":helmet_off=true
		if arg.begins_with("--seconds="):seconds=clampf(float(arg.trim_prefix("--seconds=")),30,120)
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	var state=root.get_node("GameState")
	if folder.is_empty() or path.is_empty() or FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024":quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json";state.backup_path=folder+"/qa_backup.json"
	state.profile=state.default_profile();state.profile.settings.sound=true
	AudioServer.set_bus_mute(0,true)
	if heavy:
		state.profile.renown=60;state.profile.region=2
		var selected={}
		for item in state.items:
			var slot=str(item.get("slot",""))
			if slot not in state.profile.equipped or str(item.get("region","")) not in ["德意志","欧洲共通"]:continue
			if not selected.has(slot) or int(item.get("price",0))>int(selected[slot].get("price",0)):selected[slot]=item
		for slot in selected:
			state.profile.equipped[slot]=selected[slot].id
			if selected[slot].id not in state.profile.owned:state.profile.owned.append(selected[slot].id)
	root.size=Vector2i(1280,720)
	var main=load("res://scenes/main.tscn").instantiate();root.add_child(main);main.set_process(false)
	main._start_match("arena",false)
	if heavy:
		for cycle in range(3):
			main.battle.autoplay=true
			if root.focus_exited.is_connected(main.battle._on_focus_lost):root.focus_exited.disconnect(main.battle._on_focus_lost)
			while not main.battle.is_finished:await process_frame
			main._start_match("arena",false)
	var b=main.battle;b.autoplay=true
	if root.focus_exited.is_connected(b._on_focus_lost):root.focus_exited.disconnect(b._on_focus_lost)
	while not b.presentation_ready or b.match_model.phase!="charge":await process_frame
	await wait_seconds(2)
	var sight=find_helmet117(b)
	if not is_instance_valid(sight):quit(3);return
	var started=Time.get_ticks_msec();var rows=[];var stages=[]
	for deactivate in [false,true,false]:
		var label=("helmet_off" if helmet_off else "viewport_off") if deactivate else "baseline_%d" % stages.size()
		var at=Time.get_ticks_msec();DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		await wait_seconds(1)
		if deactivate:
			if helmet_off:sight.set_process(false)
			else:RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
		var frames=Engine.get_frames_drawn();var x=float(b.match_model.fighters[0].x)
		var next=0
		while Time.get_ticks_msec()-at<int(seconds*1000):
			await process_frame
			if Time.get_ticks_msec()>=next:
				next=Time.get_ticks_msec()+1000
				rows.append({"label":label,"seconds":(Time.get_ticks_msec()-started)/1000.0,"phase_seconds":(Time.get_ticks_msec()-at)/1000.0,"engine_seconds":Time.get_ticks_msec()/1000.0,"static_bytes":OS.get_static_memory_usage(),"texture_bytes":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),"buffer_bytes":Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),"nodes":get_node_count(),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),"frames":Engine.get_frames_drawn(),"paused":b.paused,"helmet_strength":sight.strength,"helmet_process":sight.is_processing()})
				FileAccess.open(folder+"/progress.json",FileAccess.WRITE).store_string(JSON.stringify(rows))
		if not b.paused or not is_equal_approx(float(b.match_model.fighters[0].x),x):failures.append("Hidden simulation advanced: "+label)
		if Engine.get_frames_drawn()-frames>2:failures.append("Hidden viewport rendered: "+label)
		if deactivate:
			if helmet_off:sight.set_process(true)
			else:RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		await wait_seconds(3)
		if not DisplayServer.window_can_draw() or Engine.get_frames_drawn()<=frames:failures.append("Window did not resume presentation: "+label)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/"+label+".png")
		stages.append({"label":label,"started":(at-started)/1000.0,"ended":(Time.get_ticks_msec()-started)/1000.0})
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"heavy":heavy,"helmet_off":helmet_off,"equipped":state.profile.equipped,"rows":rows,"stages":stages,"started_engine_msec":started,"scope":"Actual paused Battle, isolated GPU, engine window-mode calls only. Baseline/off/baseline viewport comparison; external guardian private-memory log is authoritative. No human input or original 40GB root-cause claim."},"\t"))
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

func find_helmet117(node:Node) -> Node:
	if node.get_script()!=null and node.get_script().resource_path=="res://scripts/visual/helmet_view.gd":return node
	for child in node.get_children():
		var found=find_helmet117(child)
		if found!=null:return found
	return null
