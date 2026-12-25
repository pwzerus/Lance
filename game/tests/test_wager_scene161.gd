extends "test_rival_scene160.gd"
## WAGER-161 screens with a QA profile on an isolated desktop. Viewport clicks
## and control-boundary riding, plus declared results for the outcome pages.

func press(id: String):
	var button = main.find_child(id,true,false)
	check(button!=null and not button.disabled,"button "+id)
	if button!=null: await click(button)

func charge(seconds: float):
	var began = Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<seconds*1000:
		await process_frame
		if is_instance_valid(main.battle) and main.battle.presentation_ready and main.battle.match_model.phase=="charge": return
	check(false,"charge never began")

func outcome(winner: int):
	# The rules test covers riding. This declares the final result only.
	var result = {"winner":winner,"player_score":5 if winner==0 else 2,"enemy_score":2 if winner==0 else 5,"passes":3,"reason":"score","player_hp":90,"enemy_hp":60}
	main._on_match_finished(result)
	main.battle.is_finished = true
	await create_timer(.6).timeout
	check(main.result_visible,"result page")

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
	state.profile.coins = 900
	state.profile.renown = 12
	for id in ["eng_armor_2","fr_lance_long_2"]: state.profile.owned.append(id)
	state.profile.equipped.armor = "eng_armor_2"
	state.profile.equipped.lance = "fr_lance_long_2"
	for n in main_numbers(): state.profile.campaign_cleared.append(n)
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1280,720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	main.show_rivals160(4)
	await page("stake_none")
	check(main.find_child("Stake_helmet",true,false).disabled and not main.find_child("Stake_armor",true,false).disabled,"stake choices")
	await press("Stake_coins")
	await page("stake_coins")
	await press("Stake_armor")
	await page("stake_armor")
	# Conceding from the pause panel loses the piece, once.
	await press("FightRival160")
	check(main.battle.staked161 and main.battle.level.equipment.lance=="trophy161_gale","staked start")
	await charge(20)
	await create_timer(.5).timeout
	main.battle._toggle_pause()
	await create_timer(.3).timeout
	check("认输" in main.battle.pause_save_notice.text,"no warning")
	await capture("pause_warning")
	main.battle.exit_requested.emit()
	await page("conceded")
	check(main.page=="rivals160" and state.profile.rivals160["4"].held=="eng_armor_2" and state.profile.rivals160["4"].losses==1,"concede")
	await press("Ransom161")
	check("eng_armor_2" in state.profile.owned and state.profile.coins==590,"ransom %d" % state.profile.coins)
	# Leaving before the first charge costs nothing.
	await press("Stake_coins")
	await press("FightRival160")
	main.battle.exit_requested.emit()
	await create_timer(.4).timeout
	check(main.page=="home" and state.profile.coins==590 and state.profile.rivals160["4"].losses==1,"charged before the start")
	# Lose a lance, win it back, then win the keepsake.
	main.show_rivals160(4)
	await press("Stake_lance")
	await press("FightRival160")
	await charge(20)
	await outcome(1)
	await page("result_lost")
	check(state.profile.rivals160["4"].held=="fr_lance_long_2","lance not taken")
	await press("Rematch160")
	check(not main.battle.staked161 and main.wager161.is_empty(),"rematch kept a stake")
	await charge(20)
	await outcome(0)
	await page("result_returned")
	check("fr_lance_long_2" in state.profile.owned,"lance not returned")
	main.show_rivals160(4)
	await press("Stake_coins")
	await press("FightRival160")
	await charge(20)
	await create_timer(1.0).timeout
	await capture("staked_ride")
	await outcome(0)
	await page("result_trophy")
	check("trophy161_gale" in state.profile.owned,"no keepsake")
	main.show_rivals160(4)
	await page("register_won")
	# Every keepsake must draw in the armoury and on the rider.
	for n in main_numbers():
		var id = main.Rivals160.Spoils.TROPHIES[n].id
		if id not in state.profile.owned: state.profile.owned.append(id)
		var item = main.Catalogue.find(state.items,id)
		state.equip(id)
		main.selected_slot = item.slot
		main.selected_item = item
		main.selected_era = -1
		main.selected_region = 0
		main.selected_quality = 0
		main.show_armory()
		await create_timer(.5).timeout
		var shown = main.armory_scroll.find_children("*","Label",true,false).filter(func(l):return l.text.trim_prefix("◆ ")==item.name)
		check(shown.size()==1 and root.get_visible_rect().encloses(shown[0].get_global_rect()),"keepsake not on the first page "+id)
		await capture("armory_%d" % n)
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"shots":shots.keys()}))
	print("WAGERSCENE161 passed=",failures.is_empty()," ",failures)
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

func main_numbers() -> Array:
	return load("res://scripts/core/rivals160.gd").numbers()
