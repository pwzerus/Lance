extends "test_tour162.gd"
## ROUTE-164 and RIVAL-165 pages plus one ridden quest bout, rendered on an
## isolated desktop. Viewport clicks and control-boundary riding, not a player.
const Journey = preload("res://scripts/core/expedition131.gd")
var told = []
var armed = ""

func ride(_label: String):
	var battle = main.battle
	battle.match_model.rng.seed = 160
	battle.ai_rng.seed = 591
	var began = Time.get_ticks_msec()
	while not main.result_visible and Time.get_ticks_msec()-began<75000:
		await process_frame
		if not is_instance_valid(battle) or not battle.presentation_ready or main.result_visible: continue
		var m = battle.match_model
		var foe = m.fighters[1]
		var gap = foe.x-m.fighters[0].x
		battle.mouse_held = gap<1700 and gap>0
		battle.pointer_height_valid120 = true
		battle.pointer_height120 = [Model.body_position(foe),Model.head_position(foe),Model.body_position(foe)][mini(2,m.pass_number-1)].y
		battle._select_guard(1)
		if m.phase=="ready" and m.pass_number>1 and armed=="" and battle.aim_label.text.begins_with("就绪"):
			armed = battle.aim_label.text
			await look("quest_armed",.05)
		if Time.get_ticks_msec()<battle.knack_until164 and battle.knack_told164 not in told:
			told.append(battle.knack_told164)
			await look("quest_told%d" % told.size(),.25)
			for label in [battle.contact_label,battle.enemy_contact_label]:
				if english and label.visible and label.text!="" and battle.status_gauges.visible:
					var wide = label.get_theme_font("font").get_string_size(Lingo.say(label.text),HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
					check(wide<=label.size.x,"hit report cut: "+Lingo.say(label.text))
	check(main.result_visible,"timed out")

func run():
	state = root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder = arg.trim_prefix("--folder=")
		if arg=="--english": english = true
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless": quit(2); return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path = folder+"/qa_profile.json"
	state.backup_path = folder+"/qa_backup.json"
	state.load_profile()
	state.profile.settings.combat_brief_v044 = true
	state.profile.settings.language = "en" if english else "zh"
	for n in range(1,33): state.profile.campaign_cleared.append(n)
	Lingo.auditing = true
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1440,810)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(.8).timeout
	main.show_levels(0); await look("levels1")
	main.level_selected = 40
	main.show_levels(3); await look("levels4")
	check(nodes(main.screen,"Label").any(func(l):return "击败后成为宿敌" in l.text),"rival promise missing")
	check(main.find_child("RivalMark40",true,false)!=null and main.find_child("RivalMark39",true,false)==null,"rival marks")
	main.show_rivals160(30); await look("rivals")
	main.show_journey(); await look("quest_lobby")
	# A saved quest between stages, holding rule cards of three schools.
	var run_state = Journey.start("quest","stout",77,"2026-12-25")
	run_state.merge({"wins":7,"stage":"pick","silver":400,"cards":["fury","riposte","spurs","opener","feint","splinter"]},true)
	state.profile.journey = run_state
	main.show_journey(); await look("quest_pick")
	var rule = Journey.offers(run_state)[1]
	check(Journey.Knacks.CARDS.has(rule),"middle card is plain")
	await click(main.find_child("Choice_"+rule,true,false))
	check(rule in state.profile.journey.cards and state.profile.journey.stage=="road","choice not taken")
	await look("quest_road")
	await click(main.find_child("Choice_ride",true,false))
	check(state.profile.journey.stage=="ready","road")
	main.JourneyUI.inventory(main,state,state.profile.journey); await look("quest_kit")
	main.show_journey(); await look("quest_ready")
	await click(main.find_child("FightJourney",true,false))
	check(is_instance_valid(main.battle) and main.battle.match_model.fighters[0].has("knack164") and not main.battle.match_model.fighters[1].has("knack164"),"cards did not enter the bout")
	await ride("quest")
	await look("quest_result")
	check(not told.is_empty() and armed!="","no card was announced")
	var han: Array = []
	if english:
		for key in texts:
			if Lingo._has_han(texts[key].replace("中文","")): han.append([key,texts[key]])
		check(han.is_empty(),"untranslated text %d" % han.size())
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"overlaps":overlaps,"spills":spills,"han":han,"glued":Lingo.audit,"told":told,"armed":armed,"texts":texts},"\t"))
	print("QUEST164 passed=",failures.is_empty()," ",failures," told=",told," armed=",armed," overlaps=",overlaps," spills=",spills," han=",han," glued=",Lingo.audit.keys())
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
