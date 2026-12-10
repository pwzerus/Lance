extends "test_gui082.gd"
## Real menu, real window pixels and viewport input on the isolated QA desktop.
const Plate=preload("res://scripts/ui/tournament_button.gd")

func by_caption(caption:String)->Button:
	for item in buttons(main):
		if item.text.begins_with(caption):return item
	check(false,"Missing button "+caption)
	return null

func move_to(point:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.position=point
	root.push_input(event,true)

func flat_pixel(button:Button)->Color:
	# Sample the face between the left rivet and the centred inscription.
	var logical:=button.get_global_rect().position+Vector2(17,button.size.y*.64)
	var image:=root.get_texture().get_image()
	var bounds:=root.get_visible_rect()
	var pixel:=Vector2i((logical-bounds.position)*Vector2(image.get_size())/bounds.size)
	return image.get_pixelv(pixel.clamp(Vector2i.ZERO,image.get_size()-Vector2i.ONE))

func expect_face(button:Button, finish:String)->void:
	await RenderingServer.frame_post_draw
	var pixel:=flat_pixel(button)
	var target:Color=Plate.PAL[finish][0]
	check(pixel.is_equal_approx(target) or Vector3(pixel.r-target.r,pixel.g-target.g,pixel.b-target.b).length()<.045,
		"Rendered "+button.text+" expected "+finish+" got "+pixel.to_html())

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.profile=state.default_profile()
	state.profile.settings.sound=false
	root.size=Vector2i(1280,720)
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await capture("camp")
	var primary:=by_caption("关卡挑战")
	if primary:
		move_to(Vector2(10,10))
		await process_frame
		await expect_face(primary,"brass")
		move_to(primary.get_global_rect().get_center())
		await process_frame
		await expect_face(primary,"brass_hover")
		primary.grab_focus()
		await capture("camp_focus")
		pointer(primary.get_global_rect().get_center())
	await process_frame
	var locked:=by_caption("未解锁")
	if locked:
		check(locked.disabled,"Locked stage accepts input")
		await expect_face(locked,"disabled")
	await capture("levels")
	click_text("返回营地")
	await process_frame
	click_text("自由对战")
	await process_frame
	click_text("中等")
	await process_frame
	var selected:=by_caption("中等")
	if selected:
		check(selected.button_pressed,"Difficulty selection lost")
		move_to(Vector2(10,10))
		await process_frame
		await expect_face(selected,"brass")
		move_to(selected.get_global_rect().get_center())
		await process_frame
		await expect_face(selected,"brass_hover")
	await capture("difficulty")
	click_text("返回营地")
	await process_frame
	root.size=Vector2i(960,540)
	await capture("camp_960")
	click_text("军械库")
	await wait_armory()
	if main.info_panel:
		var tab:Button=main.info_panel.get_node("CompareTab")
		check(tab.button_pressed,"Compare tab selection lost")
		check(tab.get_theme_stylebox("pressed").content_margin_top==4,"Compact tab grew")
		check(tab.size.y<36,"Compact tab height changed")
		click_text("装备数值")
		await process_frame
		check(main.info_panel.get_node("DetailsTab").button_pressed,"Details tab did not activate")
	await capture("armory_960")
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"captures":captures},"  "))
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
