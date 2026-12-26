extends "test_tour162.gd"
## LEVEL-167 pages and two ridden bouts (one pass, five passes), rendered on an
## isolated desktop. Viewport clicks and control-boundary riding, not a player.
var seen_rule = ""
var section = "" # pages, one, five or full; empty runs all

func fight(number: int, tag: String):
	main._start_level(number)
	await ready_to_charge()
	var battle = main.battle
	battle.match_model.rng.seed = 160
	battle.ai_rng.seed = 591
	check(battle.match_model.max_passes167=={130:1,200:5,151:3}[number],"passes of %d" % number)
	# Fixture: feather blows, so the five-pass screens are filled to the last column.
	if tag=="full":
		for rider in battle.match_model.fighters:
			rider.stats.power = .3
	var began = Time.get_ticks_msec()
	var shot = false
	var late = false
	while not main.result_visible and Time.get_ticks_msec()-began<110000:
		await process_frame
		if not is_instance_valid(battle) or main.result_visible: continue
		var m = battle.match_model
		var foe = m.fighters[1]
		var gap = foe.x-m.fighters[0].x
		battle.mouse_held = gap<2300 and gap>0
		battle.pointer_height_valid120 = true
		battle.pointer_height120 = Model.body_position(foe).y
		battle._select_guard(1)
		if not shot and m.phase=="charge" and gap<4600 and battle.aim_label.get_parent().visible:
			shot = true
			seen_rule = battle.aim_label.text
			check(seen_rule==main.Campaign.Rules.notice(main.current_level.rules167),"rule not told: "+seen_rule)
			await look(tag+"_charge",.02)
		if tag=="full":
			for rider in m.fighters:
				rider.hp = 100.0
				rider.balance = 100.0
				rider.head_load = 0.0
				rider.consciousness = 100.0
			if not late and m.pass_number==5 and m.phase=="charge" and gap<3000:
				late = true
				await look("full_pass5",.02)
	check(main.result_visible,"timed out %d" % number)
	if tag=="full": check(late and int(main.pending_result.passes)==5,"five passes were not ridden")
	check(int(main.pending_result.pass_limit167)==main.result_timeline.pass_limit167,"timeline columns")
	await look(tag+"_result")

func run():
	state = root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder = arg.trim_prefix("--folder=")
		if arg=="--english": english = true
		if arg.begins_with("--part="): section = arg.trim_prefix("--part=")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless": quit(2); return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path = folder+"/qa_profile.json"
	state.backup_path = folder+"/qa_backup.json"
	state.load_profile()
	state.profile.settings.combat_brief_v044 = true
	state.profile.settings.language = "en" if english else "zh"
	state.profile.coins = 9000
	state.profile.renown = 400
	state.profile.campaign_cleared = range(1,81)
	for slot in {"armor":"eng_armor_5","helmet":"fr_helmet_5","shield":"eng_shield_5","lance":"eng_lance_long_5","horse":"horse_e4"}:
		var id = {"armor":"eng_armor_5","helmet":"fr_helmet_5","shield":"eng_shield_5","lance":"eng_lance_long_5","horse":"horse_e4"}[slot]
		state.profile.owned.append(id)
		state.profile.equipped[slot] = id
	Lingo.auditing = true
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1440,810)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(.8).timeout
	if section=="" or section=="pages": await pages()
	state.profile.campaign_cleared = range(1,200)
	if section=="" or section=="one": await fight(130,"one")
	if section=="" or section=="five": await fight(200,"five")
	if section=="" or section=="full": await fight(200,"full")
	if section!="pages":
		await reviews()
	wrap_up()

func pages():
	await look("home")
	# A finished c39 campaign goes straight on to level 81.
	main.show_levels(); await look("levels9")
	check(main.level_chapter==8 and main.level_selected==81,"did not open at 81")
	check(main.find_child("ChapterTab9",true,false)!=null and main.find_child("ChapterTab8",true,false)==null,"second page of tabs")
	check(main.find_child("HouseRule167",true,false)!=null,"rule missing on the level page")
	await click(main.find_child("ChapterPagePrevious",true,false))
	check(main.level_chapter==8 and main.find_child("ChapterTab1",true,false)!=null,"previous page")
	await look("tabs1")
	await click(main.find_child("ChapterTab1",true,false))
	check(main.level_chapter==0 and main.find_child("HouseRule167",true,false)==null,"chapter 1 changed")
	state.profile.campaign_cleared = range(1,200)
	main.level_selected = 0
	main.show_levels(19); await look("levels20")
	check(main.find_child("ChapterTab20",true,false)!=null and main.find_child("ChapterPageNext",true,false).disabled,"last page of tabs")
	main.level_selected = 190
	main.show_levels(18); await look("levels19")
	main.show_rivals160(5); await look("rivals_top")
	check(main.find_child("RivalScroll167",true,false).scroll_vertical==0,"register not at the top")
	main.show_rivals160(190); await look("rivals_190")
	var scroll = main.find_child("RivalScroll167",true,false)
	var picked = main.find_child("Rival190",true,false)
	check(scroll.get_global_rect().encloses(picked.get_global_rect()),"chosen rival is off the list")
	check(main.find_child("RivalRule167",true,false)!=null,"rival rule missing")

func reviews():
	check(int(main.current_level.number)!=200 or 200 in state.profile.campaign_cleared or int(main.pending_result.winner)!=0,"level 200 not saved")
	var won = int(main.pending_result.winner)==0
	if won and int(main.current_level.number)==200: check(nodes(main.screen,"Label").any(func(l):return l.text=="两百关全部通过"),"no finale")
	main._show_contact_review120(main.battle.exchange_log if is_instance_valid(main.battle) and "exchange_log" in main.battle else [])
	await look("five_review")
	var review = main.screen.get_node_or_null("ContactReview120")
	if review!=null:
		for button in nodes(review,"Button"):
			if "马力" in button.text:
				await click(button)
				break
		await look("five_pace")
	print("LEVELS167 won=",won," ",main.pending_result)

func wrap_up():
	var han: Array = []
	if english:
		for key in texts:
			if Lingo._has_han(texts[key].replace("中文","")): han.append([key,texts[key]])
		check(han.is_empty(),"untranslated text %d" % han.size())
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"overlaps":overlaps,"spills":spills,"han":han,"glued":Lingo.audit,"texts":texts},"\t"))
	print("LEVELS167 passed=",failures.is_empty()," ",failures," overlaps=",overlaps," spills=",spills," han=",han," glued=",Lingo.audit.keys())
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
