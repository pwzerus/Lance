extends SceneTree

# Low-memory integration test. No rendering or physical input is asserted.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var folder=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder=arg.trim_prefix("--folder=")
	var state=root.get_node("GameState")
	if DisplayServer.get_name()!="headless" or folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	AudioServer.set_bus_mute(0,true)
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	for i in range(12): await process_frame
	main.show_journey()
	main.choose_journey("light",-1)
	main.fight_journey()
	if not is_instance_valid(main.battle):
		quit(2)
		return
	main.battle.autoplay = true
	var start=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<3000: await process_frame
	var snapshot=JSON.stringify(state.profile.journey)
	state.load_profile()
	var success=main.current_level.get("expedition",false) and main.page=="battle" and not state.profile.journey.is_empty() and snapshot==JSON.stringify(state.profile.journey)
	var file=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":success,"version":main.build_version,"stage":state.profile.journey.get("stage","")}))
	file.close()
	await main._shutdown_and_quit()
	if not success: quit(1)
