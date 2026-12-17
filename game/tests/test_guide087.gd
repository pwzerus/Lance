extends SceneTree
## Actual running Battle + viewport/key injection. No direct fighter poses,
## forced hits, shortened distances or time-scale acceleration.
const Model = preload("res://scripts/core/joust_match.gd")
const Guide = preload("res://scripts/core/practice_guide.gd")
var folder = ""
var main
var state
var failures: Array = []
var timeline: Array = []
var guide: Guide
var mouse_down = false
var forward_down = false
var mouse_only = false
var compact = false
var timing_cues139: Array=[]
var last_cue139=""
var corrections139=0
var elite = false
var partial120 = false
var resume_test = false
var resumed = false
var paused_once = false
var last_stage = -1
var last_pointer_time = 0.0
var entered_stage = 0.0
var first_aim_sent = false
var match_count = 1
var continue_clicks122 = 0
var coach_wait_observed122 = false
var continue_test122 = false
var deferred_torso122 = false
var continued_torso139 = false
var button_attempts122: Array = []
var middle_resets122 = 0

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok and message not in failures: failures.append(message)
func mouse_button(button: int, pressed: bool) -> void:
	var event=InputEventMouseButton.new()
	event.button_index=button;event.pressed=pressed;event.position=Vector2(800,420)
	root.push_input(event,true)
func urge(value: bool) -> void:
	if value==mouse_down:return
	mouse_down=value
	mouse_button(MOUSE_BUTTON_LEFT,value)
func forward(value: bool) -> void:
	if value==forward_down:return
	forward_down=value
	if mouse_only:
		if value:
			for _i in range(3): mouse_button(MOUSE_BUTTON_WHEEL_UP,true)
		else:
			# A middle click is a press/release pair. Leaving it held grabs
			# the GUI mouse focus at the reset point and steals later clicks.
			mouse_button(MOUSE_BUTTON_MIDDLE,true)
			mouse_button(MOUSE_BUTTON_MIDDLE,false)
			middle_resets122+=1
	else:
		var event=InputEventKey.new()
		event.keycode=KEY_W;event.physical_keycode=KEY_W;event.pressed=value
		Input.parse_input_event(event)
func guard_slot(slot: int) -> void:
	if main.battle.guard_slot==slot:return
	if mouse_only:
		var button:Button=main.battle.guard_buttons[slot]
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true
		click.position=button.get_global_rect().get_center()
		root.push_input(click,true)
		click=click.duplicate();click.pressed=false;root.push_input(click,true)
		return
	var event=InputEventKey.new()
	event.keycode=KEY_1+slot;event.physical_keycode=KEY_1+slot;event.pressed=true
	root.push_input(event,true)
func aim_angle(angle: float) -> void:
	var battle=main.battle
	var fighter:Dictionary=battle.match_model.fighters[0]
	var target=Model.hand_position(fighter)+Vector2(150,sin(angle)*Model.lance_length(fighter))
	var point=battle.world.get_global_transform_with_canvas()*target
	# Only height controls the lance. Keep the scripted pointer inside the
	# battlefield when its hand-relative X goes offscreen during close-ups.
	point.x=clampf(point.x,100,1340)
	check(battle.combat_safe_rect().has_point(point),"Guide bot aim fell under HUD at step %d: %s" % [guide.step,str(point)])
	var event=InputEventMouseMotion.new()
	event.position=point;event.relative=Vector2(0,5)
	root.push_input(event,true)
func aim_body() -> void:
	var model=main.battle.match_model
	var fighter:Dictionary=model.fighters[0]
	var target=Model.body_position(model.fighters[1])
	# Follow the instruction on the exposed-torso step. The coach now
	# covers the face, so point at the lower chest, not the shield rim.
	if guide.step==6:target=target.lerp(Model.flank_position(model.fighters[1]),.38)
	if fighter.acted or fighter.broken or model.phase!="charge":return
	var battle=main.battle
	# A real player can see the tip lag during a camera transition. Repeating
	# a static world point through the moving camera instead pitched the whole
	# lance above or below the field. Correct observed error with mouse motion
	# only, at the existing 5 Hz cadence. Never write a pointer target or pose.
	if not battle.last_mouse_aim127.is_finite():
		aim_angle(asin(clampf((target.y-Model.hand_position(fighter).y)/Model.lance_length(fighter),-.629,.548)))
		return
	var miss=target.y-Model.tip_position(fighter).y
	if absf(miss)<4.0:return
	var motion=InputEventMouseMotion.new()
	var field:Rect2=battle.combat_safe_rect().grow(-3)
	var old:Vector2=battle.last_mouse_aim127
	var scale_y=battle.get_canvas_transform().get_scale().y
	var dy=clampf(miss*scale_y*.62,-65.0,65.0)
	motion.position=Vector2(old.x,clampf(old.y+dy,field.position.y,field.end.y))
	motion.relative=motion.position-old
	check(field.has_point(motion.position),"Course correction outside the playfield")
	root.push_input(motion,true)
	corrections139+=1
func capture(name_value: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/"+name_value+".png")
func find_button122(node: Node, caption: String) -> Button:
	if node is Button and node.text==caption and node.is_visible_in_tree():return node
	for child in node.get_children():
		var found=find_button122(child,caption)
		if found!=null:return found
	return null
func click_button122(caption: String) -> bool:
	var button=find_button122(main.screen,caption)
	check(button!=null and not button.disabled,"Missing enabled lesson button: "+caption)
	if button==null or button.disabled:return false
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT;click.position=button.get_global_rect().get_center();click.pressed=true
	var attempt={"caption":caption,"step":guide.step if guide!=null else 0,"middle_reset_clicks":middle_resets122,"pressed_signal":false,"point":str(click.position)}
	button_attempts122.append(attempt)
	button.pressed.connect(func():attempt.pressed_signal=true,CONNECT_ONE_SHOT)
	root.push_input(click,true)
	click=click.duplicate();click.pressed=false;root.push_input(click,true)
	await process_frame
	return true
func prepare_battle() -> void:
	var battle=main.battle
	if root.focus_exited.is_connected(battle._on_focus_lost):root.focus_exited.disconnect(battle._on_focus_lost)
	mouse_down=false;forward_down=false
	entered_stage=Time.get_ticks_msec()/1000.0
	first_aim_sent=false
	last_pointer_time=0.0

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg=="--mouse-only":mouse_only=true
		if arg=="--compact":compact=true
		if arg=="--elite":elite=true
		if arg=="--partial":partial120=true
		if arg=="--resume-test":resume_test=true
		if arg=="--continue-test":continue_test122=true
	state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not "qa_" in str(state.save_path) or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json";state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	state.profile.settings.sound=false
	state.profile.settings.mouse_only=mouse_only
	if elite:
		state.profile.region=2
		state.profile.renown=60
		var selected={}
		for item in state.items:
			var slot=str(item.get("slot",""))
			if slot not in state.profile.equipped or str(item.get("region","")) not in ["德意志","欧洲共通"]:continue
			if not selected.has(slot) or int(item.get("price",0))>int(selected[slot].get("price",0)):selected[slot]=item
		for slot in selected:
			state.profile.equipped[slot]=selected[slot].id
			if selected[slot].id not in state.profile.owned:state.profile.owned.append(selected[slot].id)
	root.size=Vector2i(960,540) if compact else Vector2i(1280,720)
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main);current_scene=main
	main.show_practice_setup()
	for _i in range(4):await process_frame
	await capture("00_practice_choice")
	if partial120:
		check(state.save_profile(),"Could not establish isolated pre-lesson save")
		# Exercise the real review CTA; its empty record list changes no rules.
		main._show_contact_review120([])
		await process_frame
		var review=main.screen.get_node("ContactReview120")
		var practice_button:Button=null
		for child in review.get_children():
			if child is Button and child.text=="专项练习：实击与格挡":practice_button=child
		check(practice_button!=null,"Review practice action missing")
		if practice_button==null:quit(1);return
		practice_button.pressed.emit()
		await process_frame
		guide=main.active_guide
		check(guide!=null and guide.step==5 and guide.first_step==5,"Review did not start three-step practice")
	else:
		if not await click_button122("第一次上马 · 开始引导"):quit(1);return
		guide=main.active_guide
		check(guide!=null and guide.step==0 and guide.first_step==0,"New player's entry did not open the complete course")
		if guide==null:quit(1);return
	prepare_battle()
	var start=Time.get_ticks_msec()/1000.0
	var done_at=-1.0
	var exit_reason122=""
	while Time.get_ticks_msec()/1000.0-start<180.0:
		await process_frame
		var now=Time.get_ticks_msec()/1000.0
		if main.page=="lesson_result":
			await capture("08_lesson_result")
			exit_reason122="lesson_result_page"
			break
		var battle=main.battle
		# PERF-088: the preparation cover intentionally rejects viewport clicks.
		# Do not mark a held bot press as delivered before the full view is ready.
		if "presentation_ready" in battle and not battle.presentation_ready:continue
		var fighter:Dictionary=battle.match_model.fighters[0]
		if resume_test and guide.step==1 and not resumed:
			resumed=true
			urge(false)
			var restart=InputEventKey.new()
			restart.keycode=KEY_R;restart.physical_keycode=KEY_R;restart.pressed=true
			root.push_input(restart,true)
			await process_frame
			check(main.active_guide==guide and guide.step==1,"R restarted the lesson instead of preserving completed actions")
			match_count+=1
			prepare_battle()
			continue
		if resume_test and guide.step==2 and not paused_once:
			paused_once=true
			var pause_key=InputEventKey.new()
			pause_key.keycode=KEY_ESCAPE;pause_key.physical_keycode=KEY_ESCAPE;pause_key.pressed=true
			root.push_input(pause_key,true)
			var held_progress=guide.hold
			var frozen_x=float(fighter.x)
			await create_timer(1.0,true,false,true).timeout
			check(battle.paused and guide.step==2 and is_equal_approx(guide.hold,held_progress) and is_equal_approx(float(fighter.x),frozen_x),"Paused lesson advanced motion or progress")
			await capture("pause_respected")
			root.push_input(pause_key,true)
			entered_stage=Time.get_ticks_msec()/1000.0
			continue
		if guide.step!=last_stage:
			timeline.append({"step":guide.step,"seconds":now-start,"match":match_count,"pass":battle.match_model.pass_number,"phase":battle.match_model.phase,"speed":fighter.speed,"aim":fighter.aim,"guard":fighter.guard,"lean":fighter.lean,"text":guide.instruction(mouse_only,battle._practice_coach_waits122())})
			last_stage=guide.step;entered_stage=now;first_aim_sent=false
			await capture("step_%02d" % guide.step)
		if not guide.coach_attacks():
			check(not battle.exchange_log.any(func(event):return int(event.attacker)==1),"Coach attacked before the defensive lesson")
		if battle._practice_coach_waits122():
			coach_wait_observed122=true
			check("下一轮" in battle.tactics_label.text and "下一轮" in battle.hint.text,"Rendered lesson HUD promised a suppressed coach attack this pass")
		if not guide.complete():
			check(not bool(state.profile.settings.get("guided_combat_v122",false)),"Revised combat completion was saved before the supported exchange finished")
		if guide.complete():
			if done_at<0:done_at=now
			urge(false);forward(false)
			if main.result_visible:
				await capture("08_lesson_result")
				exit_reason122="completed_result"
				break
			if now-done_at>1.0 and is_instance_valid(battle.lesson_result_button):
				var finish=InputEventMouseButton.new()
				finish.button_index=MOUSE_BUTTON_LEFT
				finish.position=battle.lesson_result_button.get_global_rect().get_center()
				finish.pressed=true;root.push_input(finish,true)
				finish=finish.duplicate();finish.pressed=false;root.push_input(finish,true)
				continue
			if now-done_at>65:
				check(false,"Lesson completed but match did not reach result after 65 seconds")
				exit_reason122="completed_result_wait_65s";break
		elif main.result_visible:
			await capture("continue_%02d" % match_count)
			urge(false);forward(false)
			var old_battle_id=battle.get_instance_id()
			var preserved_step=guide.step
			if not await click_button122("继续本次练习"):
				exit_reason122="continue_button_unavailable";break
			check(is_instance_valid(main.battle) and main.battle.get_instance_id()!=old_battle_id,"Continue button did not start a new actual match")
			check(main.active_guide==guide and guide.step==preserved_step,"Continue button discarded earned lesson progress")
			if not is_instance_valid(main.battle) or main.battle.get_instance_id()==old_battle_id:
				exit_reason122="continue_did_not_start_match";break
			if preserved_step==6 and deferred_torso122:continued_torso139=true
			continue_clicks122+=1;match_count+=1
			prepare_battle()
			continue
		match guide.step:
			0:urge(true)
			1:urge(guide.peak_speed<guide.cruise+55.0)
			2:
				urge(false)
				if not first_aim_sent and now-entered_stage>.15:
					aim_angle(.30);first_aim_sent=true
			3:guard_slot(0)
			4:forward(not guide.leaned)
			5,6:
				forward(false)
				if continue_test122 and not continued_torso139 and guide.step==6:
					# Deliberately defer the torso task through ordinary input.
					# The real match must end before its Continue button is used.
					deferred_torso122=true;urge(false)
					if now-last_pointer_time>.20:
						aim_angle(-.60);last_pointer_time=now
				else:
					var cue=str(battle.hint.text)
					if cue!=last_cue139:
						last_cue139=cue
						timing_cues139.append([guide.step,battle.match_model.pass_number,cue,roundi(fighter.stamina),roundi(fighter.speed)])
					if "现在按住催马" in cue:urge(true)
					elif "回力" in cue or "留力冲刺" in cue or fighter.acted or battle.match_model.phase!="charge":urge(false)
					if now-last_pointer_time>.20:
						aim_body();last_pointer_time=now
			7:
				urge(false);guard_slot(1);forward(true)
				if not first_aim_sent:aim_angle(-.60);first_aim_sent=true
	urge(false);forward(false)
	if exit_reason122.is_empty():exit_reason122="lesson_deadline_180s"
	check(guide.complete(),"Course unfinished at step %d after %.2f wall seconds; exit=%s" % [guide.step,Time.get_ticks_msec()/1000.0-start,exit_reason122])
	var saved=state._read_save(state.save_path)
	if guide.complete():
		check(guide.support_verified and guide.combat_verified(),"Course completed without surviving a supported shield exchange")
		check(bool(state.profile.settings.get("guided_practice_v087",false))==(not partial120),"Partial practice incorrectly changed full tutorial completion")
		check(bool(state.profile.settings.get("guided_combat_v122",false)),"Completed full or partial combat course did not record revised completion")
		check(not saved.is_empty() and bool(saved.settings.get("guided_practice_v087",false))==(not partial120),"Saved tutorial completion does not match the completed scope")
		check(not saved.is_empty() and bool(saved.settings.get("guided_combat_v122",false)),"Revised combat completion did not survive reading the QA save")
		check(not guide.last_contact.is_empty() and not guide.last_block.is_empty(),"Completion lacked actual outgoing contact or shield interception")
		check(not guide.last_solid.is_empty() and not guide.last_solid.get("glanced",true) and guide.last_solid.get("zone","") in ["body","flank"],"Eight-step lesson lacked an actual exposed-torso solid hit")
	else:
		check(not bool(state.profile.settings.get("guided_combat_v122",false)) and not bool(saved.get("settings",{}).get("guided_combat_v122",false)),"Unfinished course incorrectly saved combat completion")
	check(state.profile.coins==state.default_profile().coins and state.profile.matches==0,"Practice incorrectly awarded money or counted a match")
	check(coach_wait_observed122,"Full course never observed the natural wait before coach retaliation")
	if continue_test122:check(deferred_torso122 and continued_torso139 and continue_clicks122>=1,"Continue-test did not defer the torso target then click an actual unfinished-result Continue button")
	var result={"passed":failures.is_empty(),"failures":failures,"timeline":timeline,"matches":match_count,"wall_seconds":Time.get_ticks_msec()/1000.0-start,"mouse_only":mouse_only,"compact":compact,"elite":elite,"partial_practice":partial120,"resumed":resumed,"pause_test":paused_once,"continue_test":continue_test122,"torso_task_deliberately_deferred":deferred_torso122,"continue_button_clicks":continue_clicks122,"coach_wait_observed":coach_wait_observed122,"last_contact":guide.last_contact,"last_solid":guide.last_solid,"last_block":guide.last_block,"support_verified":guide.support_verified,"combat_completion_saved":bool(saved.get("settings",{}).get("guided_combat_v122",false)),"scope":"Real-time background Battle; viewport mouse/guard/menu events and Input.parse_input_event keyboard. Optional continue-test deliberately raises the lance and releases spur at the torso task until a natural unfinished match result, then clicks Continue and resumes ordinary torso input. No OS input, forced hit, fabricated result or pose changes."}
	result.pointer_corrections139=corrections139
	result.torso_continue139=continued_torso139
	result.timing_cues139=timing_cues139
	result.exit_reason=exit_reason122;result.button_attempts=button_attempts122;result.middle_reset_clicks=middle_resets122
	var report=FileAccess.open(folder+"/report.json",FileAccess.WRITE);report.store_string(JSON.stringify(result,"\t"));report.close()
	main.sounds.set_enabled(false);main._close_battle();main.queue_free()
	await create_timer(.15,true,false,true).timeout
	print("GUIDE087 ",failures)
	quit(0 if failures.is_empty() else 1)
