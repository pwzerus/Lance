extends "test_route139.gd"
## RIVAL-160 flow on an isolated desktop with a QA profile. Viewport clicks and
## control-boundary riding. Not OS input and not a human playtest.
var main
var state
var part = "flow"

# The register scrolls: rows past its edge are reachable, not lost.
func scrolled(node: Node) -> bool:
	while node!=null:
		if node is ScrollContainer: return true
		node = node.get_parent()
	return false

func page(label: String):
	await create_timer(.7).timeout
	for b in main.screen.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not scrolled(b): check(root.get_visible_rect().encloses(b.get_global_rect()),"outside %s %s" % [label,b.name])
	for l in main.screen.find_children("*","Label",true,false):
		if l.is_visible_in_tree() and not scrolled(l): check(root.get_visible_rect().encloses(l.get_global_rect()),"text outside %s %s" % [label,l.text.left(12)])
	await capture(label)

func ride(label: String):
	var battle = main.battle
	check(is_instance_valid(battle),"no battle "+label)
	if not is_instance_valid(battle): return
	battle.match_model.rng.seed = 160
	battle.ai_rng.seed = 591
	var spoken = ""
	var began = Time.get_ticks_msec()
	while not main.result_visible and Time.get_ticks_msec()-began<75000:
		await process_frame
		if not is_instance_valid(battle) or not battle.presentation_ready or main.result_visible: continue
		var m = battle.match_model
		var foe = m.fighters[1]
		var gap = foe.x-m.fighters[0].x
		battle.mouse_held = gap<1700 and gap>0
		battle.pointer_height_valid120 = true
		battle.pointer_height120 = Model.body_position(foe).y
		battle._select_guard(1)
		if m.pass_number==1 and m.phase=="charge" and gap<4100 and gap>3000:
			spoken = battle.aim_label.text if battle.aim_label.get_parent().visible else ""
			if label=="second": await capture("callout")
	check(main.result_visible,"timed out "+label)
	return spoken

func run():
	state = root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder = arg.trim_prefix("--folder=")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless": quit(2); return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path = folder+"/qa_profile.json"
	state.backup_path = folder+"/qa_backup.json"
	state.load_profile()
	state.profile.settings.combat_brief_v044 = true
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1280,720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	check(main.find_child("OpenRivals160",true,false)==null,"register offered before any rival")
	# First clear of an introducing level: use the real reward and result page.
	state.profile.campaign_cleared = [1,2,3]
	main.current_level = main.Campaign.level(state.items,5)
	main.current_mode = "arena"
	main.page = "battle"
	main.session_id = "clear4"
	main.reward = state.award_level("clear5",5,1)
	main.pending_result = {"winner":0,"player_score":5,"enemy_score":2,"passes":3,"reason":"score","player_hp":90,"enemy_hp":60}
	main._clear_screen()
	main.show_result()
	await page("unlock")
	await click(main.find_child("NewRival160",true,false))
	check(main.page=="rivals160" and main.rival_selected160==5,"unlock link")
	await page("register_new")
	var matches = state.profile.matches
	await click(main.find_child("FightRival160",true,false))
	check(main.battle!=null and main.battle.level.has("rival160"),"rival did not start")
	var quiet = await ride("first")
	check(not "他记得" in str(quiet),"spoke of a memory he lacks")
	await page("result_first")
	check(state.profile.matches==matches+1,"bout counted once")
	var entry = state.profile.rivals160["5"].duplicate(true)
	check(entry.wins+entry.losses+entry.draws==1 and not entry.aims.is_empty(),"no memory saved")
	await click(main.find_child("Rematch160",true,false))
	check(main.battle!=null and main.battle.level.rival160.callout==main.Rivals160.callout(entry),"rematch ignored the new memory")
	var said = await ride("second")
	check("他记得" in str(said),"memory not announced: "+str(said))
	await page("result_second")
	entry = state.profile.rivals160["5"].duplicate(true)
	check(entry.wins+entry.losses+entry.draws==2,"second bout")
	state.load_profile()
	check(state.profile.rivals160["5"]==entry,"reload")
	for n in main.Rivals160.numbers():
		if n not in state.profile.campaign_cleared: state.profile.campaign_cleared.append(n)
	state.profile.rivals160["80"] = {"wins":3,"losses":2,"draws":1,"last":1,"aims":[0,0,1],"guards":[1,1,2],"held":""}
	await click(main.find_child("RivalHome160",true,false))
	check(main.battle==null and main.page=="home","camp button left the bout open")
	await page("home")
	await click(main.find_child("OpenRivals160",true,false))
	await click(main.find_child("Rival80",true,false))
	check(main.rival_selected160==80,"card selection")
	await page("register_full")
	# Ordinary campaign play still uses its own route.
	main._start_level(1)
	check(not main.battle.level.has("rival160") and main.battle.ai_controller.passes160.is_empty(),"campaign became a rival bout")
	main._close_battle()
	main.show_home()
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"entry":entry,"said":said,"shots":shots.keys()}))
	print("RIVALSCENE160 passed=",failures.is_empty()," ",failures," said=",said," ",entry)
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
