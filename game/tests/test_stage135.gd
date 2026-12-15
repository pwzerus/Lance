extends "test_play087.gd"
## Render the actual campaign route in an isolated desktop. This is the
## production autoplay (continuous head tracking), not a seeded hit.
func run()->void:
	var state=root.get_node("GameState")
	var folder=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or DisplayServer.get_name()=="headless" or not state.save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	for n in range(1,11):state.profile.campaign_cleared.append(n)
	state.profile.settings.combat_brief_v044=true
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1280,720)
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await create_timer(1).timeout
	main._start_level(11)
	var battle=main.battle
	if not is_instance_valid(battle):quit(2);return
	prepare(battle,132000)
	var stamps={}
	var contacts=[]
	var start=Time.get_ticks_msec()
	var first_read=-1.0
	while not main.result_visible and Time.get_ticks_msec()-start<95000:
		await process_frame
		if not battle.presentation_ready or main.result_visible:continue
		var model=battle.match_model
		var actor=model.fighters[1]
		var brain=battle.ai_controller
		if model.phase=="charge" and model.pass_number==1:
			var stage=""
			if actor.guard>.39 and actor.guard<.5:stage="opening"
			if actor.guard>.59 and actor.guard<.90:stage="moving"
			if actor.guard>.95 and not model.fighters[0].acted:stage="raised"
			if brain.guard>.95 and first_read<0:first_read=brain.elapsed-brain.last_observation_time
			if stage!="" and not stamps.has(stage):
				stamps[stage]=[model.time_elapsed,actor.guard,actor.shield,absf(actor.x-model.fighters[0].x)]
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png(folder+"/"+stage+".png")==OK,"screenshot")
	for hit in battle.exchange_log:
		if hit.get("type","")=="hit" and hit.attacker==0:contacts.append([hit["pass"],hit.zone,hit.get("damage",0)])
	check(main.result_visible,"campaign result timed out")
	check(stamps.has("opening") and stamps.has("moving") and stamps.has("raised"),"missing visible movement")
	check(first_read>.65,"guard before delayed observation")
	check(not contacts.is_empty() and contacts[0][0]==1 and contacts[0][1]=="shield","held line missed shield")
	var report={"passed":failures.is_empty(),"failures":failures,"level":battle.level.number,"seed":132000,"frames":stamps,"contacts":contacts,
		"winner":main.pending_result.get("winner",-2),"read_age":first_read,"scope":"Campaign 11, Main autoplay, isolated GPU render. QA only."}
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(report))
	print("STAGE135 ",report)
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
