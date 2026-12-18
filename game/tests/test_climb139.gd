extends "test_route139.gd"
## Earn the purse in live matches. Expand kit choices using game buttons,
## then reload the physical QA profile before the next stage.
var ledger=[]
var avatar
var camp

func buy139(slot:String,id:String,cost:int):
	camp.selected_slot=slot
	camp.selected_item={}
	camp.show_armory()
	await create_timer(.65).timeout
	var purse=int(avatar.profile.coins)
	var card=camp.armory_cards.get(id)
	if card==null:
		check(false,"missing card "+id)
		return
	await click(card)
	check(camp.selected_item.get("id","")==id,"select "+id)
	var action=camp.info_panel.get_node_or_null("PurchaseOrEquip")
	check(action!=null and not action.disabled and action.text.contains(str(cost)),"live price "+id)
	await capture("buy_"+id)
	if not failures.is_empty():return
	await click(camp.find_child("PurchaseOrEquip",true,false))
	check(id in avatar.profile.owned and avatar.profile.coins==purse-cost,"debit "+id)
	if not failures.is_empty():return
	await click(camp.find_child("PurchaseOrEquip",true,false))
	avatar.load_profile()
	check(avatar.profile.equipped[slot]==id and avatar.profile.coins==purse-cost,"reload "+id)
	ledger.append(["bought",id,purse,avatar.profile.coins])
	camp.show_home()
	await create_timer(.65).timeout
	await capture("wear_"+id)

func match139(n:int,trial:int)->bool:
	camp._start_level(n)
	if not is_instance_valid(camp.battle):
		check(false,"missing unlocked stage "+str(n))
		return false
	var b=camp.battle
	var number=132045+trial
	b.match_model.rng.seed=number
	b.ai_rng.seed=number+431
	var old=avatar.profile.coins
	var time=Time.get_ticks_msec()
	var next_obs=0.0
	while not camp.result_visible and Time.get_ticks_msec()-time<115000:
		await process_frame
		if not b.presentation_ready or camp.result_visible:continue
		var m=b.match_model
		if m.phase!="charge":continue
		var me=m.fighters[0]
		var other=m.fighters[1]
		var gap=other.x-me.x
		b.mouse_held=gap>0 and not me.acted and gap<1600
		if m.time_elapsed>=next_obs:
			next_obs=m.time_elapsed+.24
			b.pointer_height_valid120=true
			b.pointer_height120=Model.body_position(other).y+4.0
			var delta_y=Model.tip_position(other).y-Model.body_position(me).y
			b._select_guard(0 if delta_y< -30 else (2 if delta_y>22 else 1))
		if gap<660 and gap>0:await capture("stage_"+str(n))
	check(camp.result_visible,"match timeout")
	if not camp.result_visible:return false
	await create_timer(.35).timeout
	var win=camp.pending_result.winner==0
	var earned=120+12*(n-1) if win else 0
	ledger.append(["stage",n,number,win,old,avatar.profile.coins])
	check(avatar.profile.coins==old+earned,"result ledger "+str(n))
	var button
	for node in camp.screen.find_children("*","Button",true,false):
		if node.text=="返回营地" and node.is_visible_in_tree():button=node
	await click(button)
	check(camp.page=="home","return to camp")
	avatar.load_profile()
	check(avatar.profile.coins==old+earned and (n in avatar.profile.campaign_cleared)==win,"stage persistence")
	return win

func run():
	avatar=root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not avatar.save_path.contains("qa_") or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")=="":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	avatar.save_path=folder+"/qa_profile.json"
	avatar.backup_path=folder+"/qa_backup.json"
	avatar.load_profile()
	avatar.profile.settings.combat_brief_v044=true
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1280,720)
	camp=load("res://scenes/main.tscn").instantiate()
	root.add_child(camp)
	current_scene=camp
	await create_timer(1.2).timeout
	check(avatar.profile.coins==35,"unexpected starting purse")
	for n in [1,2,3]:
		var cleared=false
		for trial in 2:
			cleared=await match139(n,trial)
			if cleared or not failures.is_empty():break
		if not cleared:check(false,"failed stage "+str(n))
		if not failures.is_empty():break
		if n==1:await buy139("horse","horse_bay",155)
		if n==2:
			await buy139("armor","tunic_quilt139",90)
			await buy139("helmet","hat_cone139",20)
		if n==3:await buy139("helmet","hat_coif139",65)
		if not failures.is_empty():break
	if failures.is_empty():
		check(avatar.profile.coins==101 and avatar.campaign_unlocked(4),"progress or late debit")
		check(avatar.save_slot(1) and avatar.load_slot(1) and avatar.profile.coins==101,"manual resume")
	var report={"failures":failures,"passed":failures.is_empty(),"ledger":ledger,"kit":avatar.profile.equipped,"shots":shots.keys()}
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("CLIMB139 ",failures)
	camp.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
