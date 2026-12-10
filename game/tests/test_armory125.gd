extends SceneTree
## Visit the shipped armoury, switch actual tabs and read the rendered controls.

var failures: Array[String] = []
var captured: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func visible_words(panel: Node) -> String:
	var lines: PackedStringArray = []
	for node in panel.find_children("*","Label",true,false):
		if node.is_visible_in_tree() and not node.is_queued_for_deletion():
			lines.append(node.text)
	return "\n".join(lines)

func check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)

func run() -> void:
	var folder := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder=arg.trim_prefix("--folder=")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless" or not root.get_node("GameState").save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1440,810)
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await process_frame
	for slot in ["shield","horse","armor","helmet","lance"]:
		main.selected_slot=slot
		main.selected_region=0
		main.selected_era=-1
		main.selected_quality=0
		main.selected_item={}
		main.show_armory()
		var panel: Control=main.info_panel
		var ready := false
		for frame in range(300):
			await process_frame
			if visible_words(panel).contains("→"):
				ready=true
				break
		check(ready,slot+" numeric change missing on comparison tab")
		if not ready: continue
		var compared=visible_words(panel)
		var label:Button=panel.get_node("DetailsTab")
		check(label.text=="装备数值",slot+" details tab name")
		label.pressed.emit()
		var token={"shield":"盾耐久","horse":"速度","armor":"胸甲防护值","helmet":"头盔防护值","lance":"枪长"}[slot]
		var details := ""
		for frame in range(120):
			await process_frame
			details=visible_words(panel)
			if details.contains(token): break
		check(details.contains(token),slot+" raw field missing")
		var screen=visible_words(main.screen)
		for obsolete in ["来源与改编说明","馆藏来源","历史考据","http://","https://"]:
			check(not screen.contains(obsolete),slot+" still exposes "+obsolete)
		if slot=="shield" or slot=="horse":
			var card:Button=main.armory_cards[main.selected_item.id]
			for frame in range(120):
				if visible_words(card).contains("×"): break
				await process_frame
			check(visible_words(card).contains("×"),slot+" card lacks numeric multiplier")
		if slot in ["armor","helmet","lance"]:
			var card: Button = main.armory_cards[main.selected_item.id]
			var expected: String = {"armor":"重量","helmet":"视野","lance":"调枪"}[slot]
			for frame in range(120):
				if visible_words(card).contains(expected): break
				await process_frame
			check(visible_words(card).contains(expected),slot+" card missing purchasing stat")
		if slot=="armor":
			var art = preload("res://scripts/visual/equipment_art.gd")
			var starter = {"armor_art":"mail_basic"}
			var regional = {"armor_art":"eng_armor_1"}
			check(art.descriptor(starter,"armor").get("image_path","")!=art.descriptor(regional,"armor").get("image_path",""),"starter and surcoat share a descriptor")
			check(art.equipment_texture(starter,"armor")!=null and art.battle_torso_for(starter,"bend",1)!=null,"starter mail textures missing")
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(folder+"/"+slot+".png")==OK,slot+" screenshot")
		captured[slot]={"comparison":compared,"detail":details}
	var file=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"slots":captured},"\t"))
	file.close()
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
