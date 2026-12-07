extends SceneTree
## Protected Dummy audio + optional isolated real Main/Battle rendering.
const Bank=preload("res://scripts/visual/sound_bank.gd")
const Mix=preload("res://scripts/core/audio_mix.gd")
var failures:Array=[]
var observations:Array=[]
var report=""
var folder=""
var checks=0

func _initialize()->void: call_deferred("run")
func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures.append(why)
		print("FEEL124_FAIL ",why)
func wait_real(seconds:float)->void:
	var until=Time.get_ticks_usec()+int(seconds*1000000)
	while Time.get_ticks_usec()<until: await process_frame
func capture(name_value:String)->void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name_value+".png"))

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="): report=arg.trim_prefix("--report=")
		if arg.begins_with("--folder="): folder=arg.trim_prefix("--folder=")
	var state=root.get_node("GameState")
	if report.is_empty() or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty(): quit(2);return
	state.save_path=report.get_base_dir()+"/qa_profile.json"
	state.backup_path=report.get_base_dir()+"/qa_backup.json"
	state.profile=state.default_profile()
	AudioServer.set_bus_mute(0,true)
	var bank=Bank.new()
	bank.music_context="off"
	root.add_child(bank)
	check(not bank.music.playing,"Battle bank starts silent")
	check(bank.streams.has("entrance"),"Imported entrance asset exists")
	if not bank.streams.has("entrance"): bank.queue_free();finish();return
	var wav:AudioStreamWAV=bank.streams.entrance
	check(wav.loop_mode==AudioStreamWAV.LOOP_DISABLED and absf(wav.get_length()-3.4)<.01,"Entrance is finite 3.4 second PCM")
	check(wav.format==AudioStreamWAV.FORMAT_16_BITS,"Entrance imports without lossy compression")
	var music_bus=AudioServer.get_bus_index(Mix.MUSIC)
	var recorder=AudioEffectRecord.new()
	recorder.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(music_bus,recorder)
	recorder.set_recording_active(true)
	bank.set_music_context("entrance")
	await wait_real(.35)
	recorder.set_recording_active(false)
	await wait_real(.12)
	var recorded=recorder.get_recording()
	check(recorded!=null and recorded.data.size()>4096,"AudioServer produces actual entrance PCM")
	if recorded:
		var peak=0.0
		for offset in range(0,recorded.data.size(),2):
			peak=maxf(peak,absf(float(recorded.data.decode_s16(offset))/32768.0))
		check(peak>.005 and peak<.2,"Mixed entrance is audible signal with headroom")
		observations.append({"entrance_recording_peak":peak,"bytes":recorded.data.size()})
		check(recorded.save_to_wav(report.get_base_dir()+"/entrance-mixed.wav")==OK,"Mixed entrance evidence saved")
	AudioServer.remove_bus_effect(music_bus,0)
	Mix.apply({"music_volume":0.0})
	check(AudioServer.is_bus_mute(music_bus) and not AudioServer.is_bus_mute(AudioServer.get_bus_index(Mix.EFFECTS)),"Music slider mutes music independently of impacts")
	Mix.apply({"music_volume":1.0})
	check(AudioServer.is_bus_mute(0),"Hardware-facing Master remains muted in QA")
	check(bank.music.playing and bank.music.stream==wav and bank.music.bus==Mix.MUSIC,"Entrance plays on Music bus")
	check(bank.voices.is_empty(),"Music uses no impact voice slots")
	bank.advance_music(.1,1.0)
	check(is_equal_approx(bank.music.volume_db,-36.0),"Contact ducks entrance by 24 dB")
	bank.advance_music(.1,1.0)
	check(is_equal_approx(bank.music.volume_db,-36.0),"Repeated duck does not accumulate attenuation")
	bank.advance_music(.1,0.0)
	check(is_equal_approx(bank.music.volume_db,-12.0),"Music gain recovers from duck")
	bank.fade_entrance()
	bank.set_paused(true)
	var before=bank.music.get_playback_position()
	bank.advance_music(1.0,0)
	await wait_real(.3)
	check(bank.music.stream_paused and absf(bank.music.get_playback_position()-before)<.05,"Pause retains music playhead")
	check(is_equal_approx(bank.music_fade_remaining,Bank.ENTRANCE_FADE),"Pause freezes fade")
	bank.set_paused(false)
	Engine.time_scale=.05
	bank.advance_music(.7,0)
	Engine.time_scale=1.0
	check(bank.music_context=="off" and not bank.music.playing,"Wall-clock charge fade stops even during slow motion")
	bank.set_enabled(false);bank.set_enabled(true)
	check(not bank.music.playing,"Re-enable never resurrects camp music in battle")
	bank.set_music_context("entrance")
	await wait_real(3.8)
	check(bank.music_context=="off" and not bank.music.playing,"Entrance naturally ends without looping")
	bank.set_music_context("entrance");bank.set_enabled(false);bank.set_enabled(true)
	check(not bank.music.playing,"Unmuting does not replay a missed entrance")
	bank.set_paused(true);bank.set_music_context("entrance");bank.set_music_context("off");bank.set_paused(false)
	check(not bank.music.playing,"Leaving during pause clears deferred music")
	bank.set_music_context("camp")
	check(bank.music.playing and bank.music.stream==bank.streams.lute_loop,"Return to camp restores only camp stream")
	bank._loop_music()
	check(bank.music.playing,"Camp completion still loops")
	bank.set_enabled(false);bank.set_enabled(true)
	check(bank.music.playing,"Camp sound toggle still resumes music")
	bank.stop_all();bank.set_enabled(true);bank.set_paused(false)
	check(bank.music.stream==null and not bank.music.playing,"Teardown releases stream and cannot restart")
	bank.queue_free()
	await wait_real(.35)
	if not folder.is_empty(): await integrated(state)
	finish()

func integrated(state)->void:
	if DisplayServer.get_name()=="headless": check(false,"Integration requires isolated renderer");return
	DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1280,720)
	state.profile.settings.sound=true
	Mix.apply(state.profile.settings)
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main);current_scene=main
	for attempt in range(2):
		main._start_match("arena",true)
		var battle=main.battle
		battle.autoplay=true
		if root.focus_exited.is_connected(battle._on_focus_lost): root.focus_exited.disconnect(battle._on_focus_lost)
		var began=Time.get_ticks_msec()
		while not battle.presentation_ready and Time.get_ticks_msec()-began<20000: await process_frame
		check(battle.presentation_ready,"Actual battle presentation becomes ready")
		check(main.sounds.music_context=="off" and not main.sounds.music.playing,"Menu bank stays silent in battle")
		check(battle.sound.music_context=="entrance" and battle.sound.music.playing,"Actual ready stage plays entrance")
		await capture("ready_%d"%attempt)
		var contact_captured=false
		var charge_seen=false
		while Time.get_ticks_msec()-began<30000 and not battle.is_finished:
			if battle.match_model.phase=="charge": charge_seen=true
			if charge_seen and not contact_captured and not battle.exchange_log.is_empty():
				contact_captured=true
				observations.append({"attempt":attempt,"event":battle.exchange_log.back(),"music_context":battle.sound.music_context,"shake":battle.shake})
				check(battle.sound.music_context=="off","Music has stopped by contact")
				await capture("contact_%d"%attempt)
				break
			await process_frame
		check(charge_seen,"Actual charge event observed")
		check(contact_captured,"Actual contact observed")
		main._close_battle()
		await wait_real(.35)
		check(main.sounds.music_context=="camp" and main.sounds.music.playing,"Exit/restart restores camp context")
	main.sounds.stop_all();main.queue_free()
	await wait_real(.4)

func finish()->void:
	var data={"passed":failures.is_empty(),"checks":checks,"failures":failures,"observations":observations,"scope":"Protected Dummy engine audio lifecycle; isolated actual rendering only when folder supplied. No human listening or OS input."}
	var file=FileAccess.open(report,FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"\t"));file.close()
	print("FEEL124 ",JSON.stringify(data))
	quit(0 if failures.is_empty() else 1)
