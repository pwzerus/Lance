extends SceneTree
## Render the real setup. A press below the title must select the whole card.
var main
var state
var folder=""
var failures=[]
var captured=[]
var width=0
var inspected=0
var stress=""
var record=[]
var cycles=80
func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, why: String) -> void:
	if not ok: failures.append(why)

func wait_ui(count: int = 6) -> void:
	for i in range(count):await process_frame

func capture(key: String) -> void:
	await wait_ui()
	await RenderingServer.frame_post_draw
	var path="%s/%d-%s.png" % [folder,width,key]
	check(root.get_texture().get_image().save_png(path)==OK,path)
	captured.append(key)
	for button in main.screen.find_children("*","Button",true,false):
		if not button.is_visible_in_tree() or button.is_queued_for_deletion():continue
		if button.get_parent() is GridContainer:continue
		var rect=button.get_global_rect()
		check(rect.position.x>=-1 and rect.position.y>=-1 and rect.end.x<=1441 and rect.end.y<=811,"out of bounds "+str(button.name))

func press(point:Vector2)->void:
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=point
		e.pressed=down
		root.push_input(e,true)
	await wait_ui()

func exercise() -> void:
	main.show_match_setup()
	await wait_ui(12)
	var buttons=[]
	for i in range(4):
		var button=main.screen.find_child("FreeTier"+str(i),true,false)
		check(button is Button,"missing tier "+str(i))
		if not button is Button:return
		buttons.append(button)
		var rect=button.get_global_rect()
		check(rect.size.y*width/1440.0>=44,"target too short")
		var note=button.find_children("*","Label",false,false)[0]
		check(rect.encloses(note.get_global_rect()),"subtitle clipped "+str(i))
		for j in range(i):
			check(not rect.intersects(buttons[j].get_global_rect()),"card overlap")
	for tier in [3,2,1,0,0,3]:
		var rect=buttons[tier].get_global_rect()
		await press(rect.position+Vector2(90,76))
		check(state.profile.settings.free_difficulty==tier,"wrong selection "+str(tier))
		for n in range(4):
			if not is_instance_valid(buttons[n]):
				check(false,"selector destroyed")
				return
			check(buttons[n].button_pressed==(n==tier),"bad toggle "+str(tier))
		if tier==1:await capture("simple")
	await capture("advanced")
	state.load_profile()
	check(state.profile.settings.free_difficulty==3,"difficulty not persisted")
	for button in main.screen.find_children("*","Button",true,false):
		if button.text=="开始练习":
			await press(button.get_global_rect().get_center())
			break
	check(main.page=="practice_setup","practice entry")
	await capture("practice")

func chapter_cards()->void:
	state.profile.campaign_cleared=range(1,25)
	main.level_selected=23
	main.show_levels(2)
	await wait_ui(10)
	# Click the upper name on an unlocked card and then a locked one.
	for n in [25,26]:
		var pick=main.screen.find_child("SelectLevel"+str(n),true,false)
		if pick==null:
			check(false,"card missing "+str(n))
			return
		check(pick.disabled==(n==26),"lock state "+str(n))
		await press(pick.get_global_rect().position+Vector2(40,48))
		if n==26:check(not pick.has_focus(),"locked card stole focus")
		check(main.level_selected==25 and main.page=="levels","selection "+str(n))
	var preview=main.screen.find_child("OpeningRead",true,false)
	check(preview!=null and preview.text.contains("护头") and preview.text.contains("实战"),"level 25 advice")
	await capture("war")
	state.profile.campaign_cleared=range(1,81)
	for n in range(1,81):
		main.level_selected=n
		main.show_levels((n-1)/10)
		await wait_ui(3)
		var hint=main.screen.find_child("OpeningRead",true,false)
		if hint==null:
			check(false,"missing briefing "+str(n))
			return
		check(hint.get_line_count()==1,"briefing wraps "+str(n))
		if n>=29:check(not hint.text.contains("提前护"),"reactive opponent telegraphed "+str(n))
		if n>=6 and n<=28:
			var offset=0 if n<=10 else (n-11)%3
			check(hint.text.contains(["护胸","护腹","护头"][offset]),"incorrect opening "+str(n))
		var panel=hint.get_parent()
		for a in panel.get_children():
			if not a is Label: continue
			var rect=a.get_global_rect()
			check(panel.get_global_rect().encloses(rect),"detail overflow "+str(n))
			for b in panel.get_children():
				if b==a or not b is Label:continue
				var overlap=rect.intersection(b.get_global_rect()).size
				check(overlap.x<3 or overlap.y<3,"detail collision "+str(n)+" "+a.text)
		inspected+=1
		if n in [10,29,80]:await capture("level"+str(n))
	state.load_profile()

func snapshot(i:int)->void:
	var skin=preload("res://scripts/visual/horse_skin.gd")
	var sample={"screen":i,"nodes":get_node_count(),"orphans":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"video":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"texture":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		"heap":OS.get_static_memory_usage(),"failure_count":failures.size(),"cloths":skin._caparison_cache.size()}
	record.append(sample)
	var temp=FileAccess.open(folder+"/sweep.json",FileAccess.WRITE)
	temp.store_string(JSON.stringify(record))
	temp.close()

func stress_cards()->void:
	root.size=Vector2i(960,540)
	await wait_ui(20)
	state.profile.campaign_cleared=range(1,81)
	snapshot(0)
	for i in range(cycles):
		var n=1 if stress=="repeat" else 1+i%80
		main.level_selected=n
		main.show_levels((n-1)/10)
		if stress=="plain":
			var queue=main.screen.get_node_or_null("OpponentArtPreparation")
			if queue:queue.free()
		await wait_ui(17 if stress=="browse" else 4)
		if i%5==4:snapshot(i+1)
	await wait_ui(60)
	snapshot(cycles+1)
	if stress in ["browse","rapid"]:
		var preparation=main.screen.get_node("OpponentArtPreparation")
		check(not preparation.is_processing() and preparation.jobs.is_empty(),"retained level not prepared")
		for sample in record:check(sample.cloths<=4,"unbounded cloth cache")
	main.show_home()
	await wait_ui(60)
	snapshot(cycles+2)
	check(record[-1].nodes<=record[0].nodes+12,"node growth")
	check(record[-1].orphans<=record[0].orphans+2,"orphan growth")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--stress="):stress=arg.trim_prefix("--stress=")
		if arg.begins_with("--cycles="):cycles=clampi(int(arg.trim_prefix("--cycles=")),1,400)
	state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await wait_ui()
	if not stress.is_empty():await stress_cards()
	else:
		for size in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1600,900)]:
			root.size=size
			width=size.x
			await wait_ui()
			await exercise()
			await chapter_cards()
	var file=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"inspected":inspected,"captures":captured.size()}))
	file.close()
	await main._shutdown_and_quit()
	if not failures.is_empty(): quit(1)
