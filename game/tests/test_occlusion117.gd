extends SceneTree
## Actual Battle scene with a fixed far-lane fallen actor. This isolates the
## occlusion clock, not impact rules, real input or autonomous play.
var failures=[]
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var path="";var folder="";var baseline=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg=="--baseline":baseline=true
	var state=root.get_node("GameState")
	if path.is_empty() or folder.is_empty() or FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or not state.save_path.contains("qa_"):quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	AudioServer.set_bus_mute(0,true);root.size=Vector2i(1280,720)
	var main=load("res://scenes/main.tscn").instantiate();root.add_child(main);current_scene=main
	main.set_process(false);main._start_match("arena",true)
	var b=main.battle;b.set_physics_process(false)
	if root.focus_exited.is_connected(b._on_focus_lost):root.focus_exited.disconnect(b._on_focus_lost)
	while not b.presentation_ready:await process_frame
	await process_frame;b.set_process(false)
	b.match_model._ensure_body115(1)
	var f:Dictionary=b.match_model.fighters[1]
	b.effects.fall(f,-1,{"zone":"body","impulse":50.0},b.riders[1],b.match_model.take_body115(1))
	var actor=b.effects.bodies.back();actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
	actor.position.x=float(b.match_model.fighters[0].x)
	var repeat_rows=[]
	for repetitions in [1,2,4,8]:
		b.rail.modulate.a=1.0
		for rider in b.riders:rider.horse_opacity=1.0
		for i in range(repetitions):b._update_views()
		repeat_rows.append({"calls_without_elapsed_time":repetitions,"rail":b.rail.modulate.a,"near_horse":b.riders[0].horse_opacity})
		if not baseline and (not is_equal_approx(b.rail.modulate.a,1.0) or not is_equal_approx(b.riders[0].horse_opacity,1.0)):failures.append("Extra physics/view callbacks spent occlusion time")
	var clock_rows=[]
	if not baseline:
		for hz in [30,60,120]:
			b.rail.modulate.a=1.0
			for rider in b.riders:rider.horse_opacity=1.0
			for tick in range(hz/2):
				for callback in range(3):b._update_views()
				b._advance_occlusion117(1.0/hz)
			clock_rows.append({"hz":hz,"rail":b.rail.modulate.a,"near_horse":b.riders[0].horse_opacity})
		for row in clock_rows:
			if absf(float(row.rail)-float(clock_rows[0].rail))>.00001 or absf(float(row.near_horse)-float(clock_rows[0].near_horse))>.00001:failures.append("Occlusion depends on frame partition")
		b.paused=true;var held=b.rail.modulate.a;b._advance_occlusion117(.5)
		if b.rail.modulate.a!=held:failures.append("Paused occlusion kept advancing")
		b.paused=false
		for rider in b.riders:
			if not rider.visible or not is_equal_approx(rider.modulate.a,1.0):failures.append("Mounted rider faded with horse")
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/occlusion.png")
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"baseline_measurement":baseline,"repeat_rows":repeat_rows,"clock_rows":clock_rows,"scope":"Fixed actual Battle/fall GPU scene; view-callback multiplicity, clock partition and pause checks. Synthetic fall setup, no real controls or physical-fall acceptance."},"\t"))
	main._close_battle();main.queue_free();await process_frame;await process_frame
	quit(0 if failures.is_empty() else 1)
