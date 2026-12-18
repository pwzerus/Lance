extends SceneTree
## Rendered, isolated campaign. No hand-written match result. Input is
## supplied to Battle at the control boundary, button clicks to this viewport.
const Model=preload("res://scripts/core/joust_match.gd")
var failures=[]
var shots={}
var folder=""
var seen=[]
var finish={}
var trough=100.0
var lowest_guard=100.0
var fastest=0.0
var passes=[]
var summaries=[]
const Status=preload("res://scripts/ui/combat_status098.gd")

func _initialize(): call_deferred("run")
func check(ok:bool, why:String):
	if not ok and why not in failures: failures.append(why)
func capture(label:String):
	if shots.has(label):return
	shots[label]=true
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder+"/"+label+".png")==OK,"shot: "+label)
func click(button:Button):
	if not is_instance_valid(button) or button.disabled or not button.is_visible_in_tree():
		check(false,"missing action")
		return
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=button.get_global_rect().get_center()
	root.push_input(e,true)
	e=e.duplicate()
	e.pressed=false
	root.push_input(e,true)
	await create_timer(.45).timeout

func run():
	var state=root.get_node("GameState")
	var args=OS.get_cmdline_user_args()
	var seed_value=132045
	var held=args.has("--held")
	var free_tier=-1
	var spent_first=args.has("--first-hat")
	for arg in args:
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--free-tier="):free_tier=clampi(int(arg.trim_prefix("--free-tier=")),0,1)
		if arg.begins_with("--seed="):seed_value=int(arg.trim_prefix("--seed="))
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")=="":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	state.profile.settings.combat_brief_v044=true
	if free_tier>=0:state.profile.settings.free_difficulty=free_tier
	if spent_first:
		check(state.purchase("hat_cone139")=="已收入军械库" and state.equip("hat_cone139"),"first hat")
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1280,720)
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await create_timer(1.1).timeout
	if free_tier>=0:main._start_match("arena",false)
	else:main._start_level(1)
	var battle=main.battle
	if not is_instance_valid(battle):quit(2);return
	battle.match_model.rng.seed=seed_value
	battle.ai_rng.seed=seed_value+431
	var started=Time.get_ticks_msec()
	var next_obs=0.0
	var start_charge=0.0
	var last_pass=-1
	while not main.result_visible and Time.get_ticks_msec()-started<135000:
		await process_frame
		if not battle.presentation_ready or main.result_visible:continue
		var m=battle.match_model
		if m.phase=="ended" and not passes.is_empty() and passes.back().contact<0 and m.fighters[0].acted:
			passes.back().contact=m.fighters[0].stamina
			passes.back().speed=m.fighters[0].speed
		if m.phase!="charge":continue
		var player=m.fighters[0]
		var enemy=m.fighters[1]
		if last_pass!=m.pass_number:
			last_pass=m.pass_number
			start_charge=m.time_elapsed
			next_obs=start_charge
			passes.append({"start":player.stamina,"last_press_at":0.0,"contact":-1.0,"coast":-1.0,"speed":0.0})
		var t=m.time_elapsed-start_charge
		var gap=enemy.x-player.x
		# The run-out continues for another 850 units past the opponent.
		# Keep holding through it only in the deliberately wasteful case.
		battle.mouse_held=held or t<1.4 or (gap<1620.0 and gap>0.0 and not player.acted)
		var lap=passes.back()
		if battle.mouse_held:lap.last_press_at=t
		if (player.acted or gap<=0) and lap.contact<0:
			lap.contact=player.stamina
			lap.speed=player.speed
		if gap<0:lap.coast=player.stamina
		if m.time_elapsed>=next_obs:
			next_obs=m.time_elapsed+.23
			battle.pointer_height_valid120=true
			battle.pointer_height120=Model.body_position(enemy).y+5.0
			var slot=1
			if held and t<4.9 and m.pass_number==1:slot=2*(int(t/.65)%2)
			else:
				var diff=Model.tip_position(enemy).y-Model.body_position(player).y
				slot=0 if diff< -30 else (2 if diff>22 else 1)
			battle._select_guard(slot)
		fastest=maxf(fastest,player.speed)
		trough=minf(trough,player.stamina)
		lowest_guard=minf(lowest_guard,player.guard_arm)
		if last_pass==1:
			if t>.75:await capture("opening")
			if t>3.3:await capture("settled")
			if held and player.stamina<.1:await capture("spent")
			if gap<640:await capture("approach")
		if not battle.exchange_log.is_empty():await capture("impact")
	check(main.result_visible,"timed out")
	for event in battle.exchange_log:
		if event.get("type")=="hit":
			var hit=Status.history_hit139(battle.exchange_log,event.attacker,event.get("pass"))
			summaries.append(Status.contact_text(hit))
			check(hit.points==event.points and hit.broke==event.broke and hit.damage==event.damage,"delayed fall replaced original score")
			seen.append([event.get("pass"),event.attacker,event.zone,event.get("damage",0),event.get("exposed_load139",0)])
		elif event.get("type")=="unseat" and event.get("ko_reason")=="impact" and event.zone in ["body","flank","head","shield"]:
			var summary=Status.history_hit139(battle.exchange_log,event.attacker,event.get("pass"))
			check(summary.get("unseated",false),"fall missing from result card")
	check(not seen.is_empty(),"no contact")
	check(fastest>=350,"could not accelerate")
	if held:
		check(trough<.1 and lowest_guard<55,"no visible exhaustion")
	else:
		check(trough>10,"paced mount unexpectedly spent")
		for lap in passes:
			if lap.contact>=0 and lap.coast>=0:check(lap.coast>lap.contact,"no recovery after crossing")
	if main.result_visible:
		await create_timer(.3).timeout
		await capture("result")
		finish={"winner":main.pending_result.get("winner",-2),"coins":state.profile.coins,"advice":main.result_progress.text}
		if held and finish.winner==0 and main.result_progress.get_meta("chapter_honor","")=="":
			check("马力已耗尽" in finish.advice or "盾臂疲劳" in finish.advice,"missing exhausted advice")
		if free_tier>=0:
			var allowed_passes=[3] if free_tier==0 else [2,3]
			check(main.result_timeline.attack_passes139==allowed_passes,"missing defensive-pass label")
			for h in seen:
				if h[1]==1:check(h[0] in allowed_passes,"offensive contact on reserved pass")
			check(main.find_child("MountUpgrade139",true,false)==null,"campaign link in free match")
		elif not held:check(finish.winner==0,"timed line did not clear opening stage")
		if free_tier<0 and spent_first and finish.winner==0:
			check(state.profile.coins==135 and main.find_child("MountUpgrade139",true,false)==null,"misleading mount hint")
			var light_link=main.find_child("FirstChoice143",true,false)
			check(light_link!=null,"no alternative for early buyer")
			if light_link!=null:
				await click(light_link)
				check(main.page=="outfit143" and main.shop_key143=="light","match the owned hat")
				await capture("finish_light143")
				check(state.profile.coins==135,"viewing costs coins")
		elif free_tier<0 and finish.winner==0 and args.has("--first-kit143"):
			var link143=main.find_child("FirstChoice143",true,false)
			check(link143!=null,"missing first workshop link")
			if link143!=null:
				await click(link143)
				check(main.page=="outfit143" and main.shop_key143=="padded","wrong starting set")
				check(state.profile.coins==155,"first set unaffordable")
				await capture("workshop143")
				await click(main.find_child("Order143",true,false))
				check(main.shop_confirm143 and state.profile.coins==155,"must wait for payment")
				await click(main.find_child("Order143",true,false))
				state.load_profile()
				check(state.profile.equipped.armor=="tunic_quilt139" and state.profile.equipped.helmet=="hat_coif139" and state.profile.coins==0,"outfit persisted")
				check(state.profile.equipped.horse=="horse_donkey" and state.campaign_unlocked(2),"starter path changed mount")
				main.show_home()
				await create_timer(.5).timeout
				await capture("newgear143")
		elif free_tier<0 and finish.winner==0:
			var link=main.find_child("MountUpgrade139",true,false)
			check(link!=null,"no upgrade link")
			if link!=null:
				await click(link)
				check(main.page=="armory" and main.selected_item.get("id")=="horse_bay","wrong preview")
				await capture("upgrade")
				await click(main.find_child("PurchaseOrEquip",true,false))
				check("horse_bay" in state.profile.owned and state.profile.coins==0,"purchase")
				await click(main.find_child("PurchaseOrEquip",true,false))
				state.load_profile()
				check(state.profile.equipped.horse=="horse_bay","equip and reload")
				main.show_home()
				await create_timer(.6).timeout
				await capture("horse")
	var report={"failures":failures,"passed":failures.is_empty(),"seed":seed_value,"held":held,"fastest":fastest,"reserve":trough,"guard_arm":lowest_guard,"hits":seen,"summary":summaries,"passes":passes,"outcome":finish,"shots":shots.keys()}
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("ROUTE139 ",report)
	# Allow Main to finish its actual mixer drain. The report carries any
	# failures to the QA driver, including when the app exits successfully.
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
