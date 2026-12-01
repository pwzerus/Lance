extends SceneTree
## Actual armoury and deferred card construction; isolated rendered QA only.
var failures=[]
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var folder="";var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	var state=root.get_node("GameState")
	if folder.is_empty() or path.is_empty() or DirAccess.dir_exists_absolute(folder) or FileAccess.file_exists(path) or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or not state.save_path.contains("qa_"):quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1440,810)
	var main=load("res://scenes/main.tscn").instantiate();root.add_child(main);current_scene=main
	for i in range(4):await process_frame
	main.selected_slot="horse";main.selected_era=-1;main.selected_region=0;main.selected_quality=0;main.selected_item={}
	main.show_armory()
	var cards:Dictionary=main.armory_cards
	if cards.size()!=10:failures.append("Expected ten horse choices, got "+str(cards.size()))
	var rows=[]
	for id in cards:
		var card:Button=cards[id]
		main.armory_scroll.ensure_control_visible(card)
		await process_frame
		# Invoke the existing selection signal, not a real mouse event.
		card.pressed.emit()
		for frame in range(120):
			await process_frame
			if frame>12 and card.get_meta("content_ready",false) and main.info_panel.get_meta("details_ready",false):break
		var names=[]
		for label in card.find_children("*","Label",true,false):
			if label.is_visible_in_tree():names.append(label.text)
		for name in ["速度","稳定","耐力"]:
			if name not in names:failures.append("Unbuilt horse trait "+str(id)+" "+name)
		await RenderingServer.frame_post_draw
		var picture=root.get_texture().get_image()
		if picture.is_empty():failures.append("Empty viewport "+str(id))
		picture.save_png(folder+"/"+str(id)+".png")
		rows.append({"id":id,"card_ready":card.get_meta("content_ready",false),"visible_labels":names,"selected":main.selected_item.get("id",""),"size":root.size})
	main.queue_free();await process_frame;await process_frame
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"scope":"Actual isolated GPU Main armoury and engine selection signals; not OS input, save migration or human usability acceptance."},"\t"))
	quit(0 if failures.is_empty() else 1)
