extends SceneTree
## Render the real setup. A press below the title must select the whole card.
var main
var state
var folder=""
var failures=[]
var captured=[]
var width=0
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

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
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
	for size in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=size
		width=size.x
		await wait_ui()
		await exercise()
	var file=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"captures":captured.size()}))
	file.close()
	await main._shutdown_and_quit()
	if not failures.is_empty(): quit(1)
