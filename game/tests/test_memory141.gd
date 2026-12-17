extends SceneTree
## Use only on the guarded, isolated desktop; do not simulate RAM exhaustion.
const Activity=preload("res://scripts/core/window_activity.gd")
const Gear=preload("res://scripts/visual/equipment_art.gd")
const Mount=preload("res://scripts/visual/horse_skin.gd")
var redraws=0
var errors=[]
var samples=[]
var folder=""

func _initialize():
	call_deferred("run")

func _sample(label):
	samples.append({"phase":label,"draws":redraws,"drawable":DisplayServer.window_can_draw(),
		"free":OS.get_memory_info().get("free",-1),"texture":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"frames":Engine.get_frames_drawn(),"ticks":Time.get_ticks_msec()})

func run():
	var state=root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or DisplayServer.get_name()=="headless" or not state.save_path.contains("qa_") or not folder.begins_with("E:/GALUMU/logs/mem141-") or DirAccess.dir_exists_absolute(folder):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.profile=state.default_profile()
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await create_timer(1.5).timeout
	var monitor
	for n in main.get_children():
		if n is Activity:monitor=n
	if not is_instance_valid(monitor) or not is_instance_valid(main.preview):
		quit(3)
		return
	main.preview.draw.connect(func():redraws+=1)
	await create_timer(.8).timeout
	_sample("camp")
	# Simulate ONLY the cache policy using current resources. No fake samples
	# are fed to the supervisor or used for admission.
	var coat=main.preview.horse_skin.coat
	monitor._check_pressure141(1300*1048576)
	var prev=monitor.trims141
	monitor._check_pressure141(820*1048576)
	monitor._check_pressure141(940*1048576)
	monitor._check_pressure141(748*1048576)
	if monitor.trims141!=prev+1 or not Gear.compact141 or not Mount.compact141:errors.append("hysteresis")
	if main.preview.horse_skin.coat!=coat or coat.get_width()<=0:errors.append("lost active coat")
	monitor._check_pressure141(1200*1048576)
	if Gear.compact141 or Mount.compact141:errors.append("cache recovery")
	monitor._poll141()
	for i in 3:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		await create_timer(.8,true,false,true).timeout
		_sample("hidden_start")
		var before=redraws
		if DisplayServer.window_can_draw():errors.append("window remained drawable")
		await create_timer(8.0,true,false,true).timeout
		_sample("hidden_end")
		if redraws!=before:errors.append("redraw while hidden")
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		await create_timer(1.4,true,false,true).timeout
		_sample("resume")
		if redraws<=before or not DisplayServer.window_can_draw():errors.append("did not resume")
	if errors.is_empty():
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(folder+"/resumed.png")!=OK:errors.append("capture")
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":errors.is_empty(),"errors":errors,"samples":samples}))
	print("MEM141 ",samples.size()," ",errors)
	if not errors.is_empty():
		quit(1)
		return
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
