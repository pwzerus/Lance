extends "test_games115.gd"
## Real Battle controls and canvas conversion; scripted mouse motion, not OS input.
var watched120:WeakRef
var command_at120=0.0
var shots120={}
var frames120=[]
var photo_busy120=false
var index120=0
var strategy120="head"
var tier120=0
var review120=false
var brace120=false
var spur_pressed120=false
var input_error120=0.0
var entry_prompt_seen120=false
func fixture_equipment120()->Dictionary:
	return {"armor":"de_armor_0","helmet":"fr_helmet_1","horse":"horse_cob","lance":"lance_long","shield":"shield_basic","caparison":"caparison_none","crest":"crest_bend"}
func play(index:int)->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--strategy="):strategy120=arg.trim_prefix("--strategy=")
		if arg.begins_with("--tier="):tier120=clampi(int(arg.trim_prefix("--tier=")),0,3)
		if arg=="--review":review120=true
		if arg=="--brace":brace120=true
	var state=root.get_node("GameState")
	var equipment=fixture_equipment120()
	for id in equipment.values():
		if id not in state.profile.owned:state.profile.owned.append(id)
	state.profile.equipped=equipment
	state.profile.settings.difficulty=1
	state.profile.settings.free_difficulty=tier120
	gear_renown=165
	await super.play(index)
	mouse_button120(MOUSE_BUTTON_LEFT,false)
	spur_pressed120=false
	if review120:
		main.show_result()
		for frame in range(8):await process_frame
		await capture("g%02d_result" % index)
		var button=find_text120(main.screen,"命中复盘")
		if button==null:failures.append("Result review button absent")
		else:
			button.pressed.emit()
			for frame in range(8):await process_frame
			await capture("g%02d_review" % index)
			var modal=main.screen.get_node_or_null("ContactReview120")
			if modal==null:failures.append("Review modal absent")
			else:
				var shown_battle=main.battle
				var shown_page=main.page
				for picker in modal.round_pickers:
					if picker.item_count>1:
						picker.select(0);picker.item_selected.emit(0)
				await capture("g%02d_review_first" % index)
				var key=InputEventKey.new();key.keycode=KEY_ESCAPE;key.pressed=true
				Input.parse_input_event(key)
				for frame in range(3):await process_frame
				if main.screen.has_node("ContactReview120"):failures.append("Esc did not close review")
				if main.page!=shown_page or main.battle!=shown_battle or not main.result_visible:failures.append("Closing review escaped the result screen")
func find_text120(node:Node,text_value:String):
	if node is Button and node.text==text_value:return node
	for child in node.get_children():
		var found=find_text120(child,text_value)
		if found!=null:return found
	return null
func configure_game(index:int,battle)->void:
	battle.match_model.rng.seed=12001+index
	battle.ai_rng.seed=12432+index
	battle.autoplay=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--solver="):
			for side in range(2):
				battle.match_model._ensure_body115(side)
				var rider=battle.match_model.bodies115[side]
				rider.body=load("res://tests/test_solver_pair115.gd").clone_body115(rider.body,load(arg.trim_prefix("--solver=")))
	index120=index;command_at120=0.0;shots120={};frames120=[];input_error120=0.0
	root.get_node("GameState").profile.settings.mouse_only=true
	entry_prompt_seen120=false;spur_pressed120=false
	watched120=weakref(battle)
	if not process_frame.is_connected(drive120):process_frame.connect(drive120)
func mouse_button120(button_index:int,pressed:bool)->void:
	var event=InputEventMouseButton.new()
	event.button_index=button_index;event.pressed=pressed
	event.position=root.get_final_transform()*Vector2(720,420)
	Input.parse_input_event(event);Input.flush_buffered_events()
func drive120()->void:
	var battle=watched120.get_ref() if watched120 else null
	if not is_instance_valid(battle) or not battle.presentation_ready or battle.is_finished:return
	var model=battle.match_model;var player=model.fighters[0];var enemy=model.fighters[1]
	if tier120==0 and "对手" in battle.aim_label.text and battle.aim_label.is_visible_in_tree():entry_prompt_seen120=true
	if model.phase!="charge":return
	if not spur_pressed120:
		mouse_button120(MOUSE_BUTTON_LEFT,true);spur_pressed120=true
	if brace120 and battle.wheel_lean<.6:
		mouse_button120(MOUSE_BUTTON_WHEEL_UP,true)
		mouse_button120(MOUSE_BUTTON_WHEEL_UP,true)
	if model.time_elapsed>=command_at120:
		command_at120=model.time_elapsed+.30
		var world_point=battle.Model.head_position(enemy)
		if strategy120=="opening" and float(enemy.guard)>.55:world_point=battle.Model.flank_position(enemy)
		elif strategy120=="body":world_point=battle.Model.body_position(enemy)
		world_point+=Vector2(0,-5 if index120%2==0 else 5)
		var point=battle.get_canvas_transform()*(world_point+battle.world.position)
		var split=battle.charge_split
		var upper:Vector2=split.world_to_panel*(world_point+battle.world.position)+split.picture.position
		if split.contains_point(upper) and split.picture.modulate.a>=.5:point=upper
		point.x=clampf(point.x,100,1340)
		var in_upper:bool=split.contains_point(point) and split.picture.modulate.a>=.5
		var projected:Vector2=split.unproject(point) if in_upper else battle.get_canvas_transform().affine_inverse()*point
		var expected_height:float=projected.y-battle.world.position.y
		# Since INPUT-127 crossing the camera seam cannot teleport the lance.
		# Intersect the anatomical range with the actual vertical mouse stroke.
		if battle.last_mouse_aim127.is_finite() and battle.pointer_height_valid120:
			var hand_y:float=battle.Model.hand_position(player).y
			var limits:Vector2=battle.Model.aim_height_limits123(player)*battle.Model.lance_input_length122(player)+Vector2.ONE*hand_y
			var prior:=clampf(battle.pointer_height120,limits.x,limits.y)
			var scale_y:float=split.world_to_panel.get_scale().y if in_upper else battle.get_canvas_transform().get_scale().y
			var delta_y:float=(point.y-battle.last_mouse_aim127.y)/scale_y
			expected_height=clampf(expected_height,limits.x,limits.y)
			if expected_height<minf(prior,prior+delta_y)-.01 or expected_height>maxf(prior,prior+delta_y)+.01:
				expected_height=clampf(prior+delta_y,limits.x,limits.y)
		var motion=InputEventMouseMotion.new();motion.position=root.get_final_transform()*point;motion.relative=Vector2(1,1)
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		if battle.combat_safe_rect().has_point(point):input_error120=maxf(input_error120,absf(float(battle.pointer_height120)-expected_height))
		var y=battle.Model.tip_position(enemy).y
		var desired_guard=0 if y<battle.Model.body_position(player).y-30 else (2 if y>battle.Model.body_position(player).y+22 else 1)
		for click in range((desired_guard-battle.guard_slot+3)%3):
			mouse_button120(MOUSE_BUTTON_RIGHT,true);mouse_button120(MOUSE_BUTTON_RIGHT,false)
	var gap=absf(player.x-enemy.x)
	var key=""
	if gap<550 and gap>430:key="approach"
	elif gap<355 and gap>320:key="close"
	elif not battle.exchange_log.is_empty():key="hit"+str(battle.exchange_log.size())
	key=str(model.pass_number)+"_"+key if not key.is_empty() else ""
	if not key.is_empty() and not shots120.has(key) and not photo_busy120:
		shots120[key]=true
		photo_busy120=true
		photo120(battle,key)
func photo120(battle,key:String)->void:
	await capture("g%02d_%s" % [index120,key])
	if is_instance_valid(battle):
		var model=battle.match_model
		frames120.append({"image":"g%02d_%s.png" % [index120,key],"time":model.time_elapsed,"projection":battle.Cues.project(model),"events":battle.exchange_log.duplicate(true),"requested_aim":battle.pointer_aim,"actual_aim":model.fighters[0].aim,"shaft_aim":model.fighters[0].get("_body_pose115",{}).get("lance_aim",model.fighters[0].aim)})
	photo_busy120=false
func inspect_game(index:int,battle,row:Dictionary)->void:
	super.inspect_game(index,battle,row)
	row.control="Mouse motion each .30 game seconds plus real engine mouse-button/scroll events through Input.parse_input_event; held spur, right-click guard, optional two-notch forward lean. Audio master muted."
	row.aim_frames=frames120.duplicate(true)
	row.difficulty_tier=tier120;row.strategy=strategy120;row.brace=brace120
	row.entry_prompt_seen=entry_prompt_seen120
	if tier120==0 and not entry_prompt_seen120:failures.append("Entry lesson was hidden by the minimal HUD")
	row.max_input_world_height_error=input_error120
	if input_error120>.001:failures.append("Input injection did not map the intended world height")

func control_scope120()->String:
	return "Actual Main/Battle, finite mouse motion every .30 game seconds plus engine left/right/wheel events, against the actual selected free-duel AI. QA save, isolated GPU, master audio muted. No OS input or human play."
