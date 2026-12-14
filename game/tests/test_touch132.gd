extends SceneTree

# Inject through the game viewport. Never capture the OS cursor or the desktop.
var folder := ""
var failures := []
var checks := 0
var main
var state
var captures := []
var render := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, msg: String) -> void:
	checks+=1
	if not ok:
		failures.append(msg)

func touch(id: int, pos: Vector2, pressed: bool=true, cancelled: bool=false) -> void:
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=pressed
	e.canceled=cancelled
	root.push_input(e,true)

func drag(id: int, pos: Vector2) -> void:
	var e=InputEventScreenDrag.new()
	e.index=id
	e.position=pos
	root.push_input(e,true)

func mouse(pos: Vector2,down: bool,device: int=0) -> void:
	var e=InputEventMouseButton.new()
	e.position=pos
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	e.device=device
	root.push_input(e,true)

func capture(label: String) -> void:
	if not render: return
	await RenderingServer.frame_post_draw
	var file=str(root.size.x)+"-"+label
	check(root.get_texture().get_image().save_png(folder+"/"+file+".png")==OK,"capture "+file)
	captures.append(file)

func exercise(left_first: bool) -> void:
	main._start_match("arena",true)
	var b=main.battle
	for i in range(250):
		await process_frame
		if b.presentation_ready: break
	check(b.presentation_ready and not b.paused,"start")
	if not b.presentation_ready: return
	var rider=b.match_model.fighters[0]
	var initial_aim=rider.aim
	var initial_target=b.pointer_aim
	var left=Vector2(125,520)
	var right=Vector2(1190,465)
	var hud=Vector2(72,763)
	touch(9,Vector2(125,42))
	check(b.touch_roles.is_empty(),"HUD acquired")
	touch(9,Vector2(125,42),false)
	if left_first: touch(4,left)
	touch(2,right)
	check(b._boost_requested132()==left_first,"aim finger spurred horse")
	check(b.pointer_aim==initial_target,"press snap")
	if not left_first: touch(4,left)
	check(b._boost_requested132() and b.touch_roles.size()==2,"two thumb boost")
	touch(6,Vector2(230,300))
	check(not b.touch_roles.has(6),"second lean stole input")
	touch(6,Vector2(230,300),false)
	drag(4,left+Vector2(4,-7))
	check(is_zero_approx(b.touch_lean),"minor thumb tremor")
	drag(4,left+Vector2(1,-99))
	check(b.touch_lean>.7 and b._boost_requested132(),"lean and boost")
	drag(2,right+Vector2(0,54))
	var lowered=b.pointer_height120
	check(b.pointer_aim>initial_target and rider.aim==initial_aim,"physical aiming must lag")
	drag(2,Vector2(623,right.y+54))
	check(is_equal_approx(b.pointer_height120,lowered),"lateral drag changed height")
	drag(2,Vector2(623,right.y+50))
	check(absf(b.pointer_height120-lowered+3.12)<.01,"relative lift")
	drag(4,left+Vector2(105,-99))
	check(not b._boost_requested132() and b.touch_lean>.7,"coast holding posture")
	drag(4,left+Vector2(75,-99))
	check(not b._boost_requested132(),"hysteresis")
	drag(4,left+Vector2(41,-99))
	check(b._boost_requested132(),"resume")
	var old_guard=rider.guard
	touch(7,hud)
	touch(7,hud,false)
	check(b.guard_slot==0 and rider.guard==old_guard,"shield moved instantly")
	check(b.guard_buttons[0].size.y>=72,"touch target")
	await physics_frame
	await physics_frame
	check(rider.boost and rider.guard!=old_guard,"model did not receive input")
	await capture("dual")
	touch(4,hud,false)
	check(b.touch_roles.size()==1 and is_zero_approx(b.touch_lean) and not b._boost_requested132(),"release over HUD")
	mouse(right,true,-1)
	check(not b._boost_requested132(),"synthetic mouse spurred")
	mouse(right,false,-1)
	touch(2,Vector2(-30,800),true,true)
	check(b.touch_roles.is_empty(),"cancelled outside view")
	var previous=b.pointer_height120
	touch(2,Vector2(830,180))
	check(b.pointer_height120==previous,"regrip snap")
	drag(2,Vector2(820,820))
	var edge=b.pointer_height120
	drag(2,Vector2(820,816))
	check(b.pointer_height120<edge,"stuck at aim limit")
	touch(4,left)
	b._on_focus_lost()
	check(b.paused and b.touch_roles.is_empty() and not b._boost_requested132(),"focus loss")
	touch(3,right)
	check(b.touch_roles.is_empty(),"input during pause")
	touch(3,right,false)
	b._toggle_pause()
	mouse(right,true)
	check(b._boost_requested132() and not b.using_touch132 and b.guard_buttons[0].size.y==44,"mouse restored")
	mouse(hud,false)
	check(not b._boost_requested132(),"mouse release")
	await capture("keyboard")
	main._close_battle()
	main.show_home()
	for i in range(8): await process_frame

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder=arg.trim_prefix("--folder=")
	state=root.get_node("GameState")
	if not state.save_path.contains("qa_") or folder.is_empty() or DirAccess.dir_exists_absolute(folder):
		quit(2)
		return
	render=DisplayServer.get_name()!="headless"
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	AudioServer.set_bus_mute(0,true)
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	for i in range(12): await process_frame
	for size in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1200,540)]:
		if render: root.size=size
		main.show_settings()
		for i in range(6): await process_frame
		await capture("settings")
		await exercise(size.x!=1280)
	var out=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"passed":failures.is_empty(),"checks":checks,"captures":captures,"failures":failures}))
	out.close()
	await main._shutdown_and_quit()
	if not failures.is_empty(): quit(1)
