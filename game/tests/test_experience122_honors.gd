extends "test_ui082.gd"
## Authored old-save/result UI fixtures, not naturally earned campaign wins.
const Honors122=preload("res://scripts/core/campaign_honors122.gd")
const Campaign122=preload("res://scripts/core/campaign.gd")
var report_path122=""
var rules_only122=false
var cases122:Array=[]
var save_roundtrip122:Dictionary={}

func json_differences122(actual:Variant,expected:Variant,path:String="$")->Array[String]:
	# Godot JSON reads every number as float. Compare exact numeric values,
	# but retain all keys, array order, booleans and non-numeric types.
	var differences:Array[String]=[]
	if (actual is int or actual is float) and (expected is int or expected is float):
		if float(actual)!=float(expected):differences.append(path+": numeric value")
	elif actual is Dictionary and expected is Dictionary:
		for key in expected:
			if not actual.has(key):differences.append(path+"."+str(key)+": missing key")
			else:differences.append_array(json_differences122(actual[key],expected[key],path+"."+str(key)))
		for key in actual:
			if not expected.has(key):differences.append(path+"."+str(key)+": extra key")
	elif actual is Array and expected is Array:
		if actual.size()!=expected.size():differences.append(path+": array length")
		for index in range(mini(actual.size(),expected.size())):
			differences.append_array(json_differences122(actual[index],expected[index],path+"[%d]" % index))
	elif typeof(actual)!=typeof(expected) or actual!=expected:
		differences.append(path+": type or value")
	return differences

func rules122()->void:
	check(json_differences122({"ids":[1.0,2.0],"flag":true},{"ids":[1,2],"flag":true}).is_empty(),"Save comparison accepts only exact numeric int/float equivalence")
	check(not json_differences122({"ids":[2,1]},{"ids":[1,2]}).is_empty(),"Save comparison rejects reordered progress")
	check(not json_differences122({"flag":1},{"flag":true}).is_empty(),"Save comparison does not treat booleans as numeric progress")
	check(not json_differences122({"nested":{}},{"nested":{"field":1}}).is_empty() and not json_differences122({"extra":1},{}).is_empty(),"Save comparison rejects missing and extra fields")
	check(not json_differences122({"value":1.01},{"value":1}).is_empty(),"Save comparison does not round changed numeric values")
	var profile={"campaign_cleared":[],"coins":321,"renown":12,"owned":["helm_nasal"],"equipped":{"helmet":"helm_nasal"}}
	var before=profile.duplicate(true)
	check(Honors122.completed_chapters(profile).is_empty() and Honors122.highest_title(profile).is_empty(),"Fresh profile has no chapter honor")
	profile.campaign_cleared=[10,10,0,81,-1,"1",true,1.5,NAN,INF]
	check(Honors122.completed_chapters(profile).is_empty(),"Boss, duplicates and invalid IDs cannot complete a chapter")
	profile.campaign_cleared=range(1,11)
	profile.campaign_cleared.erase(4)
	check(Honors122.completed_chapters(profile).is_empty(),"A chapter with a missing ordinary level stays incomplete")
	profile.campaign_cleared.append(4)
	check(Honors122.completed_chapters(profile)==[0],"All ten distinct valid levels complete the first chapter")
	check(Honors122.earned_title(profile,4,{"first_clear":true,"level":4},true)==Honors122.title(0),"Filling an old chapter gap can earn its honor without replaying its boss")
	check(Honors122.earned_title(profile,4,{"first_clear":false,"level":4},true).is_empty(),"Replay receipt cannot repeat first completion")
	check(Honors122.earned_title(profile,4,{"first_clear":true,"level":4},false).is_empty(),"A loss cannot show a new honor")
	check(Honors122.earned_title(profile,4,{},true).is_empty(),"Duplicate award callback without receipt cannot repeat honor")
	check(Honors122.earned_title(profile,4,{"first_clear":true,"level":5},true).is_empty(),"Receipt must belong to the result's level")
	for endpoint in range(10,Campaign122.COUNT+1,10):
		profile.campaign_cleared=range(1,endpoint+1)
		var expected:int=endpoint/10-1
		var title=Honors122.highest_title(profile)
		check(title==str(Campaign122.CHAPTERS[expected])+"优胜","Honor uses actual chapter name "+str(endpoint))
		check(Honors122.earned_title(profile,endpoint,{"first_clear":true,"level":endpoint},true)==title,"Each first full chapter has one result honor "+str(endpoint))
		cases122.append({"completed_through":endpoint,"chapters":Honors122.completed_chapters(profile),"title":title})
	profile.campaign_cleared=range(71,81)
	check(Honors122.completed_chapters(profile)==[7] and Honors122.highest_title(profile)==Honors122.title(7),"Highest completed chapter derives from actual clears, not array size")
	profile.campaign_cleared=range(1,201)
	profile.campaign_cleared.append(200);profile.campaign_cleared.append(201)
	check(Honors122.completed_chapters(profile).size()==20 and Honors122.title(20).is_empty() and Honors122.earned_title(profile,201,{"first_clear":true,"level":201},true).is_empty(),"No chapter 21 or level 201 honor")
	var full_before=profile.duplicate(true)
	Honors122.highest_title(profile);Honors122.completed_chapters(profile);Honors122.earned_title(profile,80,{"first_clear":true,"level":80},true)
	check(profile==full_before,"Honor readers do not mutate profile, currency, ownership or equipment")
	profile.erase("campaign_cleared")
	check(profile.coins==before.coins and profile.renown==before.renown and profile.owned==before.owned and profile.equipped==before.equipped,"Presentation does not add economic resources")
	check(Honors122.highest_title(profile).is_empty() and Honors122.highest_title({"campaign_cleared":"invalid"}).is_empty(),"Legacy missing and malformed progress fields are safe")

func result_fixture122(number:int,session:String)->void:
	main._clear_screen()
	main.current_level=Campaign122.level(state.items,number)
	main.current_mode=str(main.current_level.mode);main.practice_match=false;main.active_guide=null
	main.session_id=session;main.page="battle"
	main._on_match_finished({"winner":0,"reason":"score","passes":3,"player_score":6,"enemy_score":1})
	main.show_result()

func ui122()->void:
	state.save_path=folder+"/qa_profile.json";state.backup_path=folder+"/qa_backup.json"
	state.profile=state.default_profile();state.profile.settings.sound=false
	AudioServer.set_bus_mute(0,true);root.size=Vector2i(960,540) if compact else Vector2i(1280,720)
	main=load("res://scenes/main.tscn").instantiate();root.add_child(main);current_scene=main
	await capture("01_new_camp")
	check(main.screen.find_child("HomeChapterHonor",true,false)==null,"New camp does not invent an honor")
	# Existing saves with all 80 clears need no extra award flag or replay.
	state.profile.campaign_cleared=range(1,81)
	check(state.save_profile(),"Save authored legacy completion fixture in QA folder")
	var completed_profile=state.profile.duplicate(true)
	var saved_digest=FileAccess.get_sha256(state.save_path)
	state.load_profile();main.show_home()
	await capture("02_legacy_complete_camp")
	var camp_honor=main.screen.find_child("HomeChapterHonor",true,false)
	check(camp_honor!=null and camp_honor.text=="荣誉 · "+Honors122.title(7),"Loaded legacy save displays its highest completed chapter")
	if camp_honor:check(camp_honor.get_line_count()==1,"Camp honor remains a single short line")
	for chapter in [4,5,6,7]:
		main.show_levels(chapter)
		await capture("03_completed_chapter_%d" % (chapter+1))
		var heading=main.screen.find_child("ChapterHeading",true,false)
		check(heading!=null and heading.text.ends_with(" · 已完成"),"Selected completed chapter has visible history "+str(chapter+1))
		for index in range(8):
			var tab=main.screen.find_child("ChapterTab%d" % (index+1),true,false)
			check(tab!=null and tab.text.begins_with("✓") and tab.tooltip_text==Honors122.title(index),"Completed tab retains short mark and actual chapter title "+str(index+1))
	check(state.profile==completed_profile and FileAccess.get_sha256(state.save_path)==saved_digest,"Reading camp and chapter honors preserves the entire legacy profile and disk save")
	# API-driven result fixtures verify the real award receipt/UI boundary;
	# these outcomes are authored and are never counted as natural play.
	state.profile=state.default_profile();state.profile.settings.sound=false;state.profile.campaign_cleared=range(1,50)
	var before=state.profile.duplicate(true)
	result_fixture122(50,"honors122-first-50")
	await capture("04_first_chapter_result")
	check(main.reward.first_clear and main.result_progress.get_meta("chapter_honor","")==Honors122.title(4),"Real first-clear receipt shows the completed chapter honor")
	check(main.result_progress.text=="章节荣誉 · "+Honors122.title(4) and main.result_progress.get_line_count()==1,"First completion uses the existing one-line result slot")
	check(state.profile.coins==int(before.coins)+Campaign122.reward_coins(50,true) and state.profile.renown==int(before.renown)+3,"Honor adds no money or renown beyond existing chapter reward")
	check(state.profile.owned==before.owned and state.profile.equipped==before.equipped and state.profile.keys().size()==before.keys().size(),"No collection, equipment or save-schema changes")
	var once=state.profile.duplicate(true)
	result_fixture122(50,"honors122-first-50")
	await capture("05_duplicate_result")
	check(main.reward.is_empty() and main.result_progress.get_meta("chapter_honor","")=="" and state.profile==once,"Duplicate callback neither repeats honor nor awards again")
	result_fixture122(50,"honors122-replay-50")
	await capture("06_replay_result")
	check(not main.reward.first_clear and main.result_progress.get_meta("chapter_honor","")=="","Replay does not repeat the first chapter completion line")
	check(state.profile.coins==int(once.coins)+Campaign122.replay_coins(50,true) and state.profile.renown==once.renown,"Replay keeps its existing purse and no additional renown")
	state.profile=state.default_profile();state.profile.settings.sound=false;state.profile.campaign_cleared=range(1,200)
	result_fixture122(200,"honors122-first-200")
	await capture("07_final_chapter_result")
	check(main.result_progress.get_meta("chapter_honor","")==Honors122.title(19) and not state.campaign_unlocked(201),"Final chapter honor creates no level 201")
	check(not buttons(main.screen).any(func(button):return button.text=="下一关"),"Final result has no next-level button")
	var persisted122=state._read_save(state.save_path)
	var differences122=json_differences122(persisted122,state.profile)
	save_roundtrip122={"saved_profile":persisted122,"in_memory_profile":state.profile.duplicate(true),"mismatches":differences122,
		"raw_variant_equal":persisted122==state.profile,"saved_sha256":FileAccess.get_sha256(state.save_path),
		"saved_first_clear_type":typeof(persisted122.get("campaign_cleared",[])[0]) if not persisted122.get("campaign_cleared",[]).is_empty() else -1,
		"memory_first_clear_type":typeof(state.profile.campaign_cleared[0])}
	check(differences122.is_empty(),"Existing save path persists the final fixture without honor fields: "+str(differences122))
	main.sounds.set_enabled(false);main.sounds.stop_all();main.queue_free();await process_frame

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--report="):report_path122=arg.trim_prefix("--report=")
		if arg=="--rules-only":rules_only122=true
		if arg=="--compact":compact=true
	state=root.get_node("GameState")
	if not "--test-profile" in OS.get_cmdline_user_args() or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():quit(2);return
	if rules_only122:
		if report_path122.is_empty() or FileAccess.file_exists(report_path122):quit(2);return
	else:
		if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless":quit(2);return
		DirAccess.make_dir_recursive_absolute(folder);report_path122=folder+"/report.json"
	rules122()
	if not rules_only122:await ui122()
	var report={"passed":failures.is_empty(),"failures":failures,"rules_only":rules_only122,"cases":cases122,"captures":captures,"save_roundtrip":save_roundtrip122,
		"scope":"Pure derived-honor rules; optional isolated GPU legacy-save and authored result/award API fixtures. No natural campaign wins, human play, new economy or save schema claimed."}
	FileAccess.open(report_path122,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("EXPERIENCE122_HONORS ",failures);quit(0 if failures.is_empty() else 1)
