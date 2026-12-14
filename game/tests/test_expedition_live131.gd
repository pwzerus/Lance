extends SceneTree
# Live engine, isolated window and QA files. Input events target game controls
# and Battle's existing autoplay drives the rider. No system input.
var folder = ""
var seconds = 540
var batch = 0
var failures = []
var state
var main
var rows = []
var started = 0
var frames = 0
var shots = {}
var runs = 0
var draws = 0
var last_result = 0
var last_check = 0
var previous = 0
var worst_ms = 0.0

func _initialize() -> void:
	call_deferred("run")

func click(name_value: String) -> void:
	var button = main.screen.find_child(name_value,true,false)
	if not button is Button or button.disabled or not button.is_visible_in_tree():
		failures.append("Unavailable "+name_value)
		return
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = button.get_global_rect().get_center()
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)

func capture(key: String) -> void:
	if shots.has(key): return
	shots[key] = true
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(folder+"/"+key+".png")!=OK: failures.append("capture "+key)

func checkpoint(done: bool) -> void:
	var file = FileAccess.open(folder+("/report.json" if done else "/heartbeat.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":done and failures.is_empty() and not rows.is_empty(),"failures":failures,
		"wall_seconds":(Time.get_ticks_msec()-started)/1000.0,"matches":rows.size(),"frames":frames,"worst_ms":worst_ms,
		"runs":runs,"draws":draws,"rows":rows,"stage":state.profile.journey.get("stage","lobby")}))
	file.close()

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--seconds="): seconds=clampi(int(arg.trim_prefix("--seconds=")),20,550)
		if arg.begins_with("--batch="): batch=int(arg.trim_prefix("--batch="))
	state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1280,720) if batch%2 else Vector2i(960,540)
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	for i in range(12): await process_frame
	click("BeginJourney")
	started=Time.get_ticks_msec()
	last_result=started
	previous=started
	while Time.get_ticks_msec()-started<seconds*1000 and failures.is_empty():
		await process_frame
		frames+=1
		var now=Time.get_ticks_msec()
		worst_ms=maxf(worst_ms,now-previous)
		previous=now
		if now-last_check>=30000:
			checkpoint(false)
			last_check=now
		if now-last_result>180000:
			failures.append("no result for 180s")
			break
		var run_state=state.profile.journey
		if main.page=="battle" and not main.result_visible: continue
		for i in range(3): await process_frame
		if main.result_visible:
			await capture("result")
			last_result=now
			var outcome=main.pending_result.winner
			if outcome==-1: draws+=1
			var previous_wins=main.current_level.number-1
			if run_state.wins!=previous_wins+int(outcome==0): failures.append("win mismatch")
			if state.profile.matches!=0 or not state.profile.campaign_cleared.is_empty(): failures.append("ordinary reward")
			rows.append([run_state.mode,run_state.wins,run_state.lives,run_state.silver,outcome,run_state.stage,run_state.payout])
			var snapshot=JSON.stringify(state.profile)
			state.load_profile()
			if JSON.stringify(state.profile)!=snapshot: failures.append("profile changed on reload")
			click("NextJourney")
			continue
		if main.page!="journey":
			failures.append("unexpected page "+main.page)
			break
		if run_state.is_empty():
			var mode=["quest","daily","endless"][(batch+runs)%3]
			click("Mode_"+mode)
			await process_frame
			await process_frame
			await capture("lobby")
			click("Choice_"+["light","long","stout"][(batch+runs+1)%3])
			runs+=1
			continue
		await capture(run_state.stage)
		match run_state.stage:
			"ready":
				click("FightJourney")
				if main.battle==null:
					failures.append("no battle")
					break
				var battle=main.battle
				battle.autoplay=true
				battle.match_model.rng.seed=90000+1000*batch+rows.size()
				battle.ai_rng.seed=battle.match_model.rng.seed+431
				if root.focus_exited.is_connected(battle._on_focus_lost):root.focus_exited.disconnect(battle._on_focus_lost)
			"pick":
				var choices=main.Journey.offers(run_state)
				click("Choice_"+choices[(batch+rows.size())%choices.size()])
			"road":
				var options=main.Journey.road(run_state)
				var preferred=options[(rows.size()+batch)%3]
				var button=main.screen.find_child("Choice_"+preferred.id,true,false)
				click("Choice_ride" if button.disabled else button.name)
			"ended":
				main.choose_journey("retire",run_state.turn)
	if rows.is_empty():failures.append("no completed match")
	checkpoint(true)
	# Use the actual shutdown path so the mixer can release looping audio.
	await main._shutdown_and_quit()
	if not failures.is_empty(): quit(1)
