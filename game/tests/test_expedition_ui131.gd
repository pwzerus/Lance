extends SceneTree
# Exercise the shipped interface at both supported extreme layouts. Prepared
# scores make terminal branches reachable; the live driver covers real fights.
var main
var state
var folder=""
var failures=[]
var captured=[]
var width=0
const Journey=preload("res://scripts/core/expedition131.gd")

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, why: String) -> void:
	if not ok: failures.append(why)

func wait_ui(count: int = 6) -> void:
	for i in range(count):await process_frame

func click(key: String) -> void:
	var button=main.screen.find_child(key,true,false)
	if not button is Button or not button.is_visible_in_tree() or button.disabled:
		failures.append("missing "+key)
		return
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=button.get_global_rect().get_center()
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func capture(key: String) -> void:
	await wait_ui()
	await RenderingServer.frame_post_draw
	var path="%s/%d-%s.png" % [folder,width,key]
	check(root.get_texture().get_image().save_png(path)==OK,path)
	captured.append(key)
	for button in main.screen.find_children("*","Button",true,false):
		if not button.is_visible_in_tree() or button.is_queued_for_deletion():continue
		if button.get_parent() is GridContainer:continue
		var rect=button.get_global_rect()
		check(rect.position.x>=-1 and rect.position.y>=-1 and rect.end.x<=1441 and rect.end.y<=811,"out of bounds "+str(button.name))

func shop() -> void:
	state.profile=state.default_profile()
	state.profile.renown=100
	state.profile.coins=5000
	for slot in ["lance","shield"]:
		main.selected_slot=slot
		main.selected_region=0
		main.selected_quality=0
		main.selected_era=-1
		main.selected_item=main.Catalogue.find(state.items,"eng_lance_light_0" if slot=="lance" else "eng_shield_0")
		main.show_armory()
		await wait_ui(45)
		var count=0
		for id in main.armory_cards:
			if main.Catalogue.find(state.items,id).has("family"):count+=1
		check(count==(18 if slot=="lance" else 6),"wrong card count "+slot)
		await capture(slot)
		var price=int(main.selected_item.price)
		var before=state.profile.coins
		click("PurchaseOrEquip")
		await wait_ui(24)
		check(before-state.profile.coins==price,"base cost "+slot)
		click("Finish1")
		await wait_ui(24)
		check(main.selected_item.id.begins_with("fr_"),"preview "+slot)
		check(state.profile.coins==before-price,"preview charged")
		await capture(slot+"-preview")
		click("PurchaseOrEquip")
		await wait_ui(24)
		check(before-state.profile.coins==price+roundi(price*.30),"finish charge "+slot)
		click("PurchaseOrEquip")
		await wait_ui(24)
		check(state.profile.equipped[slot]==main.selected_item.id,"equip "+slot)
		state.load_profile()
		check(state.profile.equipped[slot]==main.selected_item.id,"reload "+slot)

func pages() -> void:
	state.profile=state.default_profile()
	main.show_home()
	await capture("home")
	click("BeginJourney")
	await wait_ui()
	click("Mode_daily")
	await capture("daily")
	click("Choice_stout")
	await capture("briefing")
	if state.profile.journey.is_empty():
		failures.append("missing run")
		return
	var journey=state.profile.journey
	check(journey.mode=="daily","wrong mode")
	Journey.settle(state.profile,1)
	main.show_journey()
	await capture("pick")
	var choice=Journey.offers(journey)[0]
	click("Choice_"+choice)
	await capture("road")
	click("Choice_ride")
	await wait_ui()
	check(journey.wins==1 and journey.stage=="ready","advance")
	main.JourneyUI.inventory(main,state,journey)
	await capture("inventory")
	journey.wins=14
	Journey.settle(state.profile,1)
	main.show_journey()
	await capture("ended")
	check(journey.payout==1000,"perfect")
	main.selected_slot="shield"
	main.selected_item=main.Catalogue.find(state.items,"shield_laurel")
	main.show_armory()
	await wait_ui(30)
	await capture("prize")
	var late=Journey.start("endless","stout",83219,"2026-12-14")
	state.profile.journey=late
	for n in range(1,54):
		Journey.settle(state.profile,1)
		if late.stage=="pick":
			check(Journey.decide(late,Journey.offers(late)[0]),"late choice")
		check(Journey.decide(late,"ride"),"late continue")
		if n in [15,31,53]:
			main.show_journey()
			await wait_ui()
			var bars=0
			var gold=0
			for child in main.screen.get_children():
				if child is ColorRect and child.position.y==181:
					bars+=1
					if child.color.is_equal_approx(main.UI.GOLD): gold+=1
			check(bars==15 and gold==n%15,"late progress "+str(n))
			await capture("endless-"+str(n))
	main.JourneyUI.inventory(main,state,late)
	await capture("all-perks")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await wait_ui()
	for size in [Vector2i(960,540),Vector2i(1280,720)]:
		root.size=size
		width=size.x
		await wait_ui()
		await pages()
		await shop()
	var file=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"captures":captured.size()}))
	file.close()
	await main._shutdown_and_quit()
	if not failures.is_empty(): quit(1)
