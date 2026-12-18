extends "test_route139.gd"
## Viewport-only events. Isolated save. Trial results are produced by normal
## practice controls. The two price paths are exercised without game rewards.
var main
var state
var checks143=0
var layout143=[]
var take143="padded"
var actual143=false
var tap143=false

func inspect143():
	var boxes:Array=[]
	for b in main.screen.find_children("*","Button",true,false):
		if not b.is_visible_in_tree():continue
		var r:Rect2=b.get_global_rect()
		check(root.get_visible_rect().encloses(r),"outside "+b.name)
		for prev in boxes:check(not r.intersects(prev),"collision "+b.name)
		boxes.append(r)
		if main.page in ["home","outfit143"] or str(b.name).begins_with("Trial"):
			check((root.get_final_transform()*r).size.y>=44,"tap area "+b.name)
		checks143+=1
	for l in main.screen.find_children("*","Label",true,false):
		if l.is_visible_in_tree() and main.page=="outfit143":
			check(root.get_visible_rect().encloses(l.get_global_rect()),"label outside "+l.name)
	layout143.append([main.page,str(root.size),boxes.size()])

func tap_at143(point: Vector2):
	for down in [true,false]:
		var e=InputEventScreenTouch.new()
		e.index=0
		e.window_id=root.get_window_id()
		e.position=root.get_final_transform()*point
		e.pressed=down
		# Via Input so the normal touch-to-pointer conversion can run.
		# Viewport.push_input injects downstream of that conversion.
		Input.parse_input_event(e)
		await process_frame
	await create_timer(.32).timeout

func pick143(id:String):
	var b=main.screen.find_child(id,true,false)
	if not is_instance_valid(b):
		check(false,"missing "+id)
		return
	if tap143:await tap_at143(b.get_global_rect().get_center())
	else:await click(b)

func finish143():
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"views":layout143,"checks":checks143,"kit":state.profile.equipped,"coins":state.profile.coins,"touch":tap143,"shots":shots.keys()}))
	print("OUTFIT143 ",checks143," ",failures)
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

func run():
	state=root.get_node("GameState")
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--look="):take143=arg.trim_prefix("--look=")
	tap143=args.has("--taps")
	actual143=args.has("--full-trial")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	state.profile.settings.combat_brief_v044=true
	if not args.has("--poor"):state.award_level("outfit143",1,1)
	var original=state.profile.duplicate(true)
	root.size=Vector2i(844,390) if args.has("--small") else Vector2i(1280,720)
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await create_timer(1.6).timeout
	if args.has("--small"):
		# The production Windows minimum is 960x540. This narrower client
		# emulates only the aspect ratio and usable pixel area on a phone.
		root.min_size=Vector2i(650,320)
		root.size=Vector2i(844,390)
		await create_timer(.7).timeout
	print("TOUCH143 ",Input.emulate_mouse_from_touch," ",root.get_final_transform()," ",root.size)
	await capture("camp")
	inspect143()
	await pick143("OpenOutfit143")
	check(main.page=="outfit143","workshop opens")
	if not failures.is_empty():finish143();return
	for key in ["ride","light","leather","padded"]:
		await pick143("Look143_"+key)
		inspect143()
		await capture(key)
		check(main.shop_key143==key,"tab "+key)
		check(state.profile==original,"preview changed save")
	await pick143("Look143_"+take143)
	var offer=main.Outfit143.quote(state.items,state.profile,take143)
	if actual143:
		await pick143("Trial143")
		if not is_instance_valid(main.battle):check(false,"no trial");finish143();return
		var b=main.battle
		if args.has("--interrupt"):
			await create_timer(2.2).timeout
			b._toggle_pause()
			await create_timer(.25).timeout
			await capture("pause")
			var restart=null
			for button in b.find_children("*","Button",true,false):
				if button.text=="重新比赛" and button.is_visible_in_tree():restart=button
			if is_instance_valid(restart):await click(restart)
			check(is_instance_valid(main.battle) and main.battle!=b and not paused,"pause restart")
			b=main.battle
			await create_timer(1.6).timeout
			b._toggle_pause()
			await create_timer(.25).timeout
			var back=null
			for button in b.find_children("*","Button",true,false):
				if button.text=="返回试配" and button.is_visible_in_tree():back=button
			if is_instance_valid(back):await click(back)
			check(main.page=="outfit143" and state.profile==original and not paused,"pause return")
			if paused:paused=false
			finish143()
			return
		b.autoplay=true
		check(b.practice and b.level.is_empty() and not b.trial_stats143.is_empty(),"trial setup")
		var loadout=b.match_model.fighters[0].stats
		for k in ["helmet_art","armor_art","horse_coat"]:
			check(loadout[k]==offer.after[k],"trial mismatch "+k)
		var start=Time.get_ticks_msec()
		while not main.result_visible and Time.get_ticks_msec()-start<112000:
			await process_frame
			if b.presentation_ready and b.match_model.phase=="charge" and b.match_model.time_elapsed>4 and not shots.has("trial"):
				await capture("trial")
		if not main.result_visible:check(false,"trial timeout");finish143();return
		await create_timer(.4).timeout
		await capture("result")
		check(b.trial_peak143>0 and b.trial_approach143>0 and b.trial_approach143<=b.trial_peak143 and b.trial_reserve143>=0 and b.trial_reserve143<=100,"trial readings")
		check(main.trial_rows143[false].reserve==0 and b.trial_approach143<b.trial_peak143,"constant spur did not tire")
		check(main.result_progress.text.contains("稍晚催马"),"no pacing hint")
		inspect143()
		check(main.result_rewards.text=="×%.2f"%(b.trial_peak143/main.Model.GALLOP_SPEED),"trial feedback")
		check(main.trial_rows143.size()==1 and main.trial_rows143.has(false),"trial summary")
		if args.has("--compare"):
			var initial_row=main.trial_rows143[false].duplicate()
			var enemy_before=b.match_model.fighters[1].stats.duplicate(true)
			var trial_seed=b.demo_seed
			await pick143("TrialCompare143")
			b=main.battle
			if main.result_visible or not is_instance_valid(b):check(false,"comparison did not start");finish143();return
			b.autoplay=true
			check(main.original143 and b.practice and trial_seed!=0 and b.demo_seed==trial_seed,"reference seed")
			check(b.match_model.fighters[1].stats==enemy_before,"opponent changed")
			for k in ["helmet_art","armor_art","horse_coat"]:
				check(b.match_model.fighters[0].stats[k]==offer.before[k],"original mismatch "+k)
			start=Time.get_ticks_msec()
			while not main.result_visible and Time.get_ticks_msec()-start<112000:await process_frame
			if not main.result_visible:check(false,"reference timeout");finish143();return
			await create_timer(.3).timeout
			check(main.trial_rows143.size()==2 and main.trial_rows143[false]==initial_row,"lost trial comparison")
			check(main.trial_rows143[true].hp==maxi(0,roundi(float(b.match_model.fighters[0].hp))),"health measurement")
			check(state.profile==original and main.reward.coins==0,"reference saved state")
			await capture("comparison")
			inspect143()
			await pick143("TrialReview143")
			check(main.screen.has_node("ContactReview120"),"reference review")
			var close=InputEventKey.new()
			close.pressed=true
			close.keycode=KEY_ESCAPE
			root.push_input(close,true)
			await create_timer(.4).timeout
			check(not main.screen.has_node("ContactReview120") and main.result_visible,"review return")
		check(main.reward.coins==0 and main.reward.renown==0,"practice rewards")
		await pick143("TrialReturn143")
		check(main.trial_rows143.is_empty(),"trial retained outside session")
		check(state.profile==original and main.page=="outfit143" and main.shop_key143==take143,"trial mutated or lost selection")
	if not failures.is_empty():finish143();return
	var buy=main.screen.find_child("Order143",true,false)
	if args.has("--poor"):
		check(buy.disabled,"overspend")
		await pick143("Back143")
		check(main.page=="home" and state.profile==original,"exit trial")
	else:
		var old=buy.get_global_rect().get_center()
		await pick143("Order143")
		await capture("confirm")
		inspect143()
		check(main.shop_confirm143 and state.profile==original,"charge before confirm")
		await pick143("Back143")
		check(not main.shop_confirm143 and state.profile==original,"cancel")
		await pick143("Order143")
		var final=main.screen.find_child("Order143",true,false)
		if not is_instance_valid(final):check(false,"payment missing");finish143();return
		check(not final.get_global_rect().has_point(old),"double tap payment")
		await pick143("Order143")
		state.load_profile()
		check(state.profile.equipped==offer.equipment and int(state.profile.coins)==155-int(offer.price),"confirmed kit persisted")
		await capture("paid")
		await pick143("Continue143")
		check(main.page=="battle" and main.current_level.get("number",0)==2,"resume campaign")
		if is_instance_valid(main.battle):
			check(main.battle.trial_stats143.is_empty() and not main.battle.practice,"trial escaped")
			await create_timer(2.0).timeout
			main._close_battle()
			main.show_home()
			await process_frame
	finish143()
