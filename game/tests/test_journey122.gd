extends "test_journey110.gd"
## Current-input campaign journey. Only legal UI purchases and natural wins
## supply growth. No OS input, human play claim, combat-state edits or grants.
const CADENCE122=.60
const DELAY122=.25
const AIM_ERROR122=-8.0
var expected_version122=""
func profile_root110()->String:return "E:/GALUMU/docs/development/logs/experience122-"
func run()->void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--expected-version="):expected_version122=argument.trim_prefix("--expected-version=")
	if expected_version122.is_empty() or str(ProjectSettings.get_setting("application/config/version"))!=expected_version122:
		push_error("Journey122 requires --expected-version matching the tested project or package")
		quit(2);return
	await super.run()
func begin_controls110(_battle,context:Dictionary)->void:
	context.next_input=-1.0;context.holding=false;context.spurring=false
	context.pass_id=-1;context.observations=[];context.commands=[]
	context.command_count=0;context.clipped_targets=0;context.max_height_error=0.0
	context.minimum_observation_age=1000000.0;context.minimum_command_gap=1000000.0;context.last_command=-1.0
func mouse_button122(battle,pressed:bool)->void:
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
	var point=Vector2(720,420)
	if is_instance_valid(battle) and battle.presentation_ready:point=battle.combat_safe_rect().get_center()
	event.position=root.get_final_transform()*point
	Input.parse_input_event(event);Input.flush_buffered_events()
func guard_key122(slot:int)->void:
	var event=InputEventKey.new();event.keycode=KEY_1+slot;event.physical_keycode=KEY_1+slot;event.pressed=true
	Input.parse_input_event(event)
	event=event.duplicate();event.pressed=false;Input.parse_input_event(event)
	Input.flush_buffered_events()
func release122(battle,context:Dictionary)->void:
	if bool(context.spurring):mouse_button122(battle,false);context.spurring=false
	if bool(context.holding):forward_key(false);context.holding=false
func drive_controls110(battle,context:Dictionary)->void:
	var model=battle.match_model
	if model.phase!="charge" or battle.is_finished:
		release122(battle,context);return
	if int(context.pass_id)!=int(model.pass_number):
		context.pass_id=model.pass_number;context.observations.clear();context.next_input=-1.0;context.last_command=-1.0
	var player=model.fighters[0];var enemy=model.fighters[1];var now=float(model.time_elapsed)
	var observations:Array=context.observations
	observations.append({"time":now,"head_y":Model103.head_position(enemy).y,"flank_y":Model103.flank_position(enemy).y,"guard":enemy.guard,"tip_y":Model103.tip_position(enemy).y,"gap":absf(player.x-enemy.x)})
	while observations.size()>1 and float(observations[1].time)<=now-DELAY122:observations.pop_front()
	# A finite queue also remains bounded if a caller accidentally freezes time.
	while observations.size()>120:observations.pop_front()
	if now<float(context.next_input) or now-float(observations[0].time)<DELAY122:return
	context.next_input=now+CADENCE122
	var seen:Dictionary=observations[0];var gap=float(seen.gap)
	var strategy=str(context.strategy)
	var want_spur=gap<1500 if strategy=="reserve" else (gap>1500 if strategy=="coast" else gap<3000)
	if want_spur!=bool(context.spurring):mouse_button122(battle,want_spur);context.spurring=want_spur
	var want_lean=gap<1600
	if want_lean!=bool(context.holding):forward_key(want_lean);context.holding=want_lean
	var target_y=float(seen.flank_y) if bool(context.low_line) or float(seen.guard)>.55 else float(seen.head_y)
	target_y+=AIM_ERROR122
	# x is deliberately a safe screen location: the production choice is world
	# height, not horizontal cursor distance. Clamp only if the target is outside
	# the legal combat viewport and record that restriction instead of bypassing it.
	var point=battle.get_canvas_transform()*(Vector2(0,target_y)+battle.world.position)
	var safe:Rect2=battle.combat_safe_rect().grow(-4.0)
	point.x=safe.get_center().x
	var unclipped_y=point.y;point.y=clampf(point.y,safe.position.y,safe.end.y)
	if not is_equal_approx(unclipped_y,point.y):context.clipped_targets+=1
	var expected_height=(battle.get_canvas_transform().affine_inverse()*point-battle.world.position).y
	var motion=InputEventMouseMotion.new();motion.position=root.get_final_transform()*point;motion.relative=Vector2(0,1)
	Input.parse_input_event(motion);Input.flush_buffered_events()
	var height_error=absf(float(battle.pointer_height120)-expected_height)
	context.max_height_error=maxf(float(context.max_height_error),height_error)
	check(battle.pointer_height_valid120 and height_error<.002,"Journey122 mouse event maps to requested world height")
	var incoming=float(seen.tip_y)
	var wanted_guard=0 if incoming<Model103.body_position(player).y-30 else (2 if incoming>Model103.body_position(player).y+22 else 1)
	if bool(context.high_guard):wanted_guard=0
	if battle.guard_slot!=wanted_guard and float(player.shield)>0:guard_key122(wanted_guard)
	context.minimum_observation_age=minf(float(context.minimum_observation_age),now-float(seen.time))
	if float(context.last_command)>=0:context.minimum_command_gap=minf(float(context.minimum_command_gap),now-float(context.last_command))
	context.last_command=now;context.command_count+=1
	if context.commands.size()<256:
		context.commands.append({"time":now,"pass":model.pass_number,"observation_time":seen.time,"target_y":target_y,"requested_world_y":expected_height,"actual_world_y":battle.pointer_height120,"guard_slot":wanted_guard,"spur":want_spur,"forward":want_lean})
func end_controls110(battle,context:Dictionary)->void:
	release122(battle,context)
	check(int(context.command_count)>0,"Journey122 delivered live battle input")
	check(float(context.minimum_observation_age)>=DELAY122-.00001,"Journey122 respects observation delay")
	if int(context.command_count)>1:check(float(context.minimum_command_gap)>=CADENCE122-.00001,"Journey122 respects finite command cadence")
	check(not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_physical_key_pressed(KEY_W),"Journey122 releases held inputs before result navigation")
func controls_report110(context:Dictionary)->Dictionary:
	return {"source":"Input.parse_input_event: mouse height, held left button, W, guard 1/2/3","command_cadence_game_seconds":CADENCE122,"observation_delay_game_seconds":DELAY122,"aim_error_world_pixels":AIM_ERROR122,"command_count":context.command_count,"clipped_targets":context.clipped_targets,"max_height_error":context.max_height_error,"minimum_observation_age":context.minimum_observation_age,"minimum_command_gap":context.minimum_command_gap,"commands":context.commands}
func scope110()->String:
	return "Current-version actual Main/Battle; persistent isolated earned save, normal rewards and UI purchases. Combat uses engine mouse/keyboard events through the production world-height route, 600ms command cadence, 250ms visible-pose delay and -8px aim offset. No fighter control fields, stats or outcomes are overwritten; no coins, items or clears are granted. Menu/card navigation and armory selection reuse the existing journey driver; first-entry briefing is skipped explicitly, so this does not verify the first-player tutorial. Muted isolated GPU; not OS input, human play or perceived difficulty. Natural failures remain in the ledger; completed_requested_segment must be checked separately from passed."
