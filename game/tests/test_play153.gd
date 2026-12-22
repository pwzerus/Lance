extends SceneTree
## Drive production UI on the QA desktop without touching OS input.
var folder=""
var failures=[]
var rows=[]
var battle
var turn=-1
var leaned=false
var centered=false
var main
var before
func _initialize():call_deferred("run")

func _physics_process(_dt:float)->bool:
	if turn>=0 and is_instance_valid(battle) and battle.presentation_ready:
		var riders=battle.match_model.fighters
		var eta=(absf(riders[0].x-riders[1].x)-330.0)/maxf(1.0,riders[0].speed+riders[1].speed)
		if turn<2 and not leaned and eta<.34:
			leaned=true
			for i in 4:wheel(MOUSE_BUTTON_WHEEL_DOWN)
			if battle.wheel_lean>-.99:failures.append("wheel down")
		if turn==1 and not centered and eta<.20:
			centered=true
			wheel(MOUSE_BUTTON_MIDDLE)
			if not is_zero_approx(battle.wheel_lean):failures.append("middle reset")
	return false

func wheel(button:int):
	var event=InputEventMouseButton.new()
	event.button_index=button
	event.position=root.get_visible_rect().get_center()
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func snap(label):
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(folder+"/"+label+".png")!=OK:failures.append("capture failed")

func click(text):
	var scope=main.screen.get_node_or_null("ContactReview120")
	if scope==null:scope=main.screen
	for button in scope.find_children("*","Button",true,false):
		if button.text.begins_with(text) and button.is_visible_in_tree():
			var event=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
			event.pressed=true
			event.position=button.get_global_rect().get_center()
			root.push_input(event,true)
			event=event.duplicate()
			event.pressed=false
			root.push_input(event,true)
			return true
	failures.append("button missing "+text)
	return false

# Source-only equipment sweep. Install the catalogue loadout before the
# staged Battle builds either rider. Never force contact, HP or a fall.
func equip_before_spawn(state,kit:Array,label:String):
	if battle.presentation_ready or not battle.staged_startup:
		failures.append("kit too late")
		return
	var gear=state.default_profile().equipped.duplicate()
	gear.shield="%s_shield_%d"%[kit[0],kit[2]]
	gear.lance="%s_lance_%s_%d"%[kit[0],kit[3],kit[4]]
	if OS.get_cmdline_user_args().has("--wardrobe158"):
		gear.horse="horse_bay" # Hold mount constant at riding speed, independent of save defaults.
		gear.armor="coat_"+label+"158"
		gear.helmet="hat_"+label+"158"
	elif kit[1]>=0:
		gear.armor="%s_armor_%d"%[kit[0],kit[1]]
		gear.helmet="%s_helmet_%d"%[kit[0],kit[1]]
	var stats=preload("res://scripts/core/catalogue.gd").stats(state.items,gear)
	var drill=preload("res://scripts/core/shield_support153.gd")
	stats.appearance=state.player_stats().appearance
	battle.match_model=preload("res://scripts/core/joust_match.gd").new("arena",stats,drill.kit(state.items),drill.SEED)
	drill.begin(battle.match_model)

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	var state=root.get_node("GameState")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_test.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	state.profile.settings.mouse_only=true
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1280,720)
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await create_timer(1.8).timeout
	main.show_practice_setup()
	await process_frame
	await snap("menu")
	before=state.profile.duplicate(true)
	var kits={}
	if OS.get_cmdline_user_args().has("--kits154"):
		# Release packages exclude tests. Resolve the fixture next to
		# this external QA script, never silently run four default drills.
		var sibling=get_script().resource_path.get_base_dir().path_join("test_pose145.gd")
		var args=OS.get_cmdline_args()
		var index=args.find("--script")
		if index>=0 and index+1<args.size() and args[index+1].is_absolute_path():
			sibling=args[index+1].get_base_dir().path_join("test_pose145.gd")
		var fixture=load(sibling)
		if fixture==null or fixture.KITS147.size()!=6:
			push_error("Missing six-kit fixture")
			quit(2)
			return
		kits=fixture.KITS158 if OS.get_cmdline_user_args().has("--wardrobe158") else fixture.KITS147
		if OS.get_cmdline_user_args().has("--broken158"):
			kits={"courier":fixture.KITS158.courier}
	var count=4 if kits.is_empty() else kits.size()
	for i in count:
		leaned=false
		centered=false
		turn=i if kits.is_empty() else (1 if OS.get_cmdline_user_args().has("--center154") else 0)
		var previous=main.battle
		var action=["盾击练习","重试同一枪","换一条来枪","换一条来枪"][i] if kits.is_empty() else ("盾击练习" if i==0 else "重试同一枪")
		if not click(action):break
		battle=main.battle
		if not is_instance_valid(battle) or previous==battle or battle.defence_line153!=maxi(0,turn-1):
			failures.append("navigation "+str(i))
			break
		if not kits.is_empty():equip_before_spawn(state,kits.values()[i],kits.keys()[i])
		var since=Time.get_ticks_msec()
		var near=false
		var frame=0
		var flight=[]
		var contacts156=[]
		var hit_at=-1
		while not main.result_visible and Time.get_ticks_msec()-since<42000:
			await process_frame
			if not battle.presentation_ready:continue
			var model=battle.match_model
			var distance=model.fighters[1].x-model.fighters[0].x
			if distance<720 and not near:
				near=true
				await snap("near"+str(i))
			if not battle.exchange_log.is_empty() and hit_at==-1:hit_at=Time.get_ticks_msec()
			for fall in battle.effects.bodies:
				if is_instance_valid(fall) and fall.body!=null and fall.fighter.direction==1:
					var rig=fall.body
					contacts156=fall.contact_history113.duplicate()
					var com=rig.system_centre()
					flight.append([fall.age,rig.down_axis().angle(),rig.omega,rig.angular_momentum(com)/rig._total_inertia(com),rig.grounded_age,com.x,com.y,rig.pelvis_omega,rig.neck_angle(),rig.spine_flex(),rig.p[rig.HEAD].y-rig.x.y])
			if hit_at>=0 and frame<120:
				if frame%4==0:await snap("contact%d_%03d"%[i,frame])
				frame+=1
		turn=-1
		if not main.result_visible:
			failures.append("timeout "+str(i))
			break
		await process_frame
		await snap("result"+str(i))
		var hit=preload("res://scripts/ui/combat_status098.gd").history_hit139(battle.exchange_log,1,1)
		rows.append({"flight":flight,"floor156":contacts156,"result":main.pending_result.duplicate(true),"events":battle.exchange_log.duplicate(true),"line":battle.defence_line153})
		if main.reward.get("coins",1)!=0 or state.profile!=before:failures.append("practice affected profile")
		if not kits.is_empty():
			rows[-1]["kit"]=kits.keys()[i]
			rows[-1]["centered"]=centered
			if OS.get_cmdline_user_args().has("--center154") and not centered:failures.append("reset missing")
			var wardrobe=OS.get_cmdline_user_args().has("--wardrobe158")
			if wardrobe or (not centered and not OS.get_cmdline_user_args().has("--center154")):
				# The old loadouts are calibrated falls. Changing mass and
				# speed changes how far the rider has rotated at contact.
				# Verify both outcomes against the actual physics and render.
				if wardrobe and not main.pending_result.get("player_unseated",false):
					if not flight.is_empty() or not contacts156.is_empty() or hit.get("zone")!="shield" or float(hit.get("balance_left",0))<=0:
						failures.append("inconsistent seated defence "+str(i))
				elif not main.pending_result.get("player_unseated",false) or contacts156.is_empty():
					failures.append("missing reference fall "+str(i))
				else:
					for landed in contacts156:
						# Leave time for the conscious rider to brace after a hip landing.
						if rows[-1].kit=="cloth" and landed.part=="head" and landed.age-contacts156[0].age<.08:
							failures.append("cloth head follows hip too quickly")
						if landed.age>contacts156[0].age+.0001:continue
						if landed.part=="head":failures.append("helmet in first contact "+str(i))
			if hit.is_empty() or battle.exchange_log.filter(func(e):return e.type=="hit").size()!=1:failures.append("invalid contact "+str(i))
			continue
		if i<2 and (hit.get("zone")!="shield" or hit.get("shield_broke",false) or bool(hit.get("unseated",false))!=(i==0)):failures.append("unexpected defence "+str(i))
		if i==0:
			if not click("命中复盘"):break
			await process_frame
			await snap("review")
			var review=main.screen.get_node_or_null("ContactReview120")
			if review==null:failures.append("review missing");break
			if review.defence_line153!=0 or review.explanations[1].text.find("后仰")==-1 or review.equipment_labels[1].text.contains("竞技场"):failures.append("review attribution")
			if not click("马力复盘"):break
			await process_frame
			await snap("pace")
			if review.pace155.size()!=2 or not review.pace_panel155.visible:failures.append("pace page")
			elif not is_equal_approx(float(hit.mount_at_contact139),float(review.pace155[1][0].reserve)):failures.append("impact snapshot")
			if not click("命中复盘"):break
			await process_frame
			if review.pace_panel155.visible:failures.append("back")
			review.closed.emit()
			await process_frame
		if i==2:
			if hit.get("zone")!="head":failures.append("high line")
			if main.pending_result.get("player_unseated",false):
				if contacts156.is_empty():failures.append("missing high-line landing")
				else:
					for first in contacts156:
						if first.age>contacts156[0].age+.0001:break
						if first.part=="head":failures.append("high-line helmet first")
		if i==3:
			if hit.get("zone")!="flank":failures.append("low line")
			if not click("返回练习场"):break
			if main.page!="practice_setup":failures.append("exit route")
	if rows.size()!=count:failures.append("incomplete")
	if OS.get_cmdline_user_args().has("--wardrobe158"):
		var falls=rows.filter(func(r):return r.result.get("player_unseated",false)).size()
		if OS.get_cmdline_user_args().has("--broken158") and falls!=1:failures.append("missing broken guard fall")
		if OS.get_cmdline_user_args().has("--center154"):
			for row in rows:
				if row.result.get("player_unseated",false) and not row.events.any(func(e):return e.get("shield_broke",false)):
					failures.append("unbroken centred guard lost saddle")
		elif falls==0:failures.append("no shield falls exercised")
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures}, "  "))
	print("PLAY153 ",rows.size()," ",failures)
	# Keep the audio mixer alive for the same drain period as a player exit.
	await main._shutdown_and_quit()
	if not failures.is_empty():quit(1)
