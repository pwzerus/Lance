extends SceneTree
## Actual Main/Battle GPU widgets with authored lesson/settings states. This
## checks visibility and text, not natural learning, human input or outcomes.
const Guide122=preload("res://scripts/core/practice_guide.gd")
var folder=""
var state
var main
var failures:Array[String]=[]
var rows:Array=[]
var captures:Array[String]=[]

func _initialize()->void:call_deferred("run")

func check(value:bool,message:String)->bool:
	if not value and message not in failures:failures.append(message)
	return value

func wait_charge122()->bool:
	var deadline=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if is_instance_valid(main.battle) and main.battle.presentation_ready and main.battle.match_model.phase=="charge":
			# Freeze only this UI fixture after the real startup/countdown. Do
			# not alter production clocks or claim natural gameplay coverage.
			main.battle.set_process(false)
			main.battle.set_physics_process(false)
			return true
	return check(false,"Actual Battle did not reach charge within 30 seconds")

func capture122(name_value:String)->void:
	if not check(captures.size()<8,"Screenshot budget exceeded"):return
	await process_frame
	await RenderingServer.frame_post_draw
	var picture=root.get_texture().get_image()
	if not check(picture!=null and not picture.is_empty(),"No GPU framebuffer: "+name_value):return
	var colors={}
	for row in range(9):
		for column in range(16):
			var point=Vector2i((column+.5)*picture.get_width()/16.0,(row+.5)*picture.get_height()/9.0)
			colors[picture.get_pixelv(point).to_rgba32()]=true
	check(colors.size()>12,"Framebuffer is blank or incomplete: "+name_value)
	if check(picture.save_png(folder+"/"+name_value+".png")==OK,"Screenshot write failed: "+name_value):captures.append(name_value+".png")

func lesson_cases122()->void:
	var battle=main.battle
	var lesson=main.active_guide
	for mouse_only in [false,true]:
		state.profile.settings.mouse_only=mouse_only
		for detailed in [false,true]:
			state.profile.settings.detailed_combat=detailed
			for aim_cues in [false,true]:
				state.profile.settings.aim_cues=aim_cues
				for sample in ["first","torso","wait","unbraced","pending"]:
					lesson.step=0 if sample=="first" else (6 if sample=="torso" else 7)
					lesson.last_contact={};lesson.last_block={};lesson.block_failure=""
					lesson.block_pending=false;lesson.support_verified=false
					battle.exchange_log.clear()
					battle.match_model.fighters[1].acted=sample=="wait"
					if sample=="unbraced":lesson.block_failure="unbraced"
					if sample=="pending":lesson.block_pending=true
					battle._update_hud()
					await process_frame
					var caption=str(battle.hint.text)
					var visible=bool(battle.hint.is_visible_in_tree())
					var panel_visible=bool(battle.aim_label.get_parent().is_visible_in_tree())
					var expected={"first":"按住左键或空格","torso":"露出的胸腹","wait":"下一轮开始瞄胸","unbraced":"未提前前倾","pending":"盾已接住；保持前倾"}[sample]
					var id="%s/detail%s/aim%s/mouse%s" % [sample,detailed,aim_cues,mouse_only]
					check(visible and panel_visible,"Lesson hint or parent hidden: "+id)
					check(expected in caption,"Required action/feedback missing: "+id+" / "+caption)
					check(caption==lesson.instruction(mouse_only,battle._practice_coach_waits122()),"Visible lesson instruction differs from current lesson: "+id)
					check(caption.begins_with("练习 %d/8" % (lesson.step+1)),"Lesson position missing: "+id)
					var bounds:Rect2=battle.hint.get_global_rect()
					check(battle.get_viewport_rect().encloses(bounds),"Lesson hint extends outside viewport: "+id)
					rows.append({"case":sample,"detailed":detailed,"aim_cues":aim_cues,"mouse_only":mouse_only,"text":caption,"hint_visible":visible,"parent_visible":panel_visible,"bounds":str(bounds)})
					if not mouse_only and sample in ["torso","unbraced"]:
						await capture122("%s_detail%d_aim%d" % [sample,int(detailed),int(aim_cues)])

func ordinary_cases122()->void:
	main._start_match("arena",false,null)
	if not await wait_charge122():return
	for detailed in [false,true]:
		state.profile.settings.detailed_combat=detailed
		for aim_cues in [false,true]:
			state.profile.settings.aim_cues=aim_cues
			main.battle._update_hud()
			await process_frame
			var caption=str(main.battle.hint.text)
			var visible=bool(main.battle.hint.is_visible_in_tree())
			check(main.battle.practice_guide==null and not main.battle.practice,"Ordinary match inherited lesson")
			check(not "教练" in caption and not "练习 " in caption,"Ordinary match contains lesson instructions")
			if not detailed:check(not visible,"Ordinary compact HUD gained an instruction row")
			rows.append({"case":"ordinary","detailed":detailed,"aim_cues":aim_cues,"text":caption,"hint_visible":visible})

func run()->void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--folder="):folder=argument.trim_prefix("--folder=")
	state=root.get_node_or_null("GameState")
	if state==null or folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not "qa_" in state.save_path or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or DisplayServer.get_name()=="headless":quit(2);return
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:quit(2);return
	state.save_path=folder+"/qa_lesson_hud122.json"
	state.backup_path=folder+"/qa_lesson_hud122.backup.json"
	state.profile=state.default_profile()
	state.profile.settings.sound=false
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1280,720)
	var scene=load("res://scenes/main.tscn")
	if not check(scene!=null,"Main scene failed to load"):await finish122();return
	main=scene.instantiate()
	if not check(is_instance_valid(main),"Main scene failed to instantiate"):await finish122();return
	root.add_child(main);current_scene=main;main.set_process(false)
	var lesson=Guide122.new()
	main._start_match("arena",true,lesson)
	if await wait_charge122():
		await lesson_cases122()
		await ordinary_cases122()
	await finish122()

func finish122()->void:
	check(rows.size()==44,"Incomplete actual UI matrix: expected 40 lesson + 4 ordinary states, got "+str(rows.size()))
	check(captures.size()==8,"Incomplete GPU screenshot matrix")
	var report={"passed":failures.is_empty(),"failures":failures,"rows":rows,"captures":captures,
		"scope":"Isolated GPU actual Main/Battle startup and visible widgets. Authored lesson indices/block feedback/acted states, settings changed in QA memory; simulation then held for deterministic UI checks. No natural course completion, actual impacts, OS input, human readability or motion acceptance claimed."}
	var output=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify(report,"\t"));output.close()
	if is_instance_valid(main):
		main._close_battle()
		main.queue_free()
	for _frame in range(3):await process_frame
	quit(0 if failures.is_empty() else 1)
