extends "test_contact_mix_v056.gd"
## Anonymous audition files from real production cue selection/playback.
## Authored force fixtures, not natural collisions or completed human tests.
const Mix122=preload("res://scripts/core/audio_mix.gd")
const STRENGTHS122=[.30,.60,.90]
const MATERIALS122=[{"zone":"head","material":"helmet"},{"zone":"body","material":"plate"},{"zone":"shield","material":"shield_wood"}]
const CAPTURE_SECONDS122=1.50
const LEAD_SECONDS122=.20
var answer_rows122:Array=[]
var pcm_sources122:Dictionary={}
var recording_hashes122:Dictionary={}
var sequence_seed122=""

func write_text122(path:String,content:String)->bool:
	if FileAccess.file_exists(path):
		check(false,"Refuse to overwrite audition evidence",{"path":path});return false
	var file=FileAccess.open(path,FileAccess.WRITE)
	if not file:
		check(false,"Audition evidence cannot be written",{"path":path});return false
	file.store_string(content);file.close();return true

func source_digest122(stream:AudioStreamWAV)->String:
	var hasher=HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256);hasher.update(stream.data)
	return hasher.finish().hex_encode()

func make_cases122()->Array:
	var cases=[]
	for strength in STRENGTHS122:
		for material in MATERIALS122:
			# Common input force/speed makes both production strength paths
			# resolve to this same value; do not replace their returned gain.
			var event={"type":"hit","zone":material.zone,"impulse":85.0*strength,"speed":900.0*strength,
				"glanced":false,"broke":false,"attacker":0,"defender":1,"shield_transfer":1.0,"shield_region":"center"}
			var stats={"helmet_material":"steel","armor_material":"plate","shield_material":"wood"}
			var before_event=event.duplicate(true);var before_stats=stats.duplicate(true)
			# Selection is pure and needs no node in the tree. A fresh selector
			# uses variant 0 for all nine, so variant cycling is not a confound.
			var selector=Bank.new();var cue=selector.impact_cue(event,stats);selector.free()
			check(event==before_event and stats==before_stats,"Cue selection preserves authored input")
			check(not cue.is_empty(),"Fixture selects a production contact cue")
			if cue.is_empty():continue
			check(cue.material==material.material and cue.kind=="solid" and int(cue.variant)==0,"Production selector preserves the intended material and fixed variant")
			check(absf(float(cue.strength)-strength)<.000001,"All three materials share the same requested presentation strength")
			check(is_finite(float(cue.db)) and is_finite(float(cue.pitch)) and float(cue.pitch)>0.0,"Selected playback values are finite")
			cases.append({"strength":strength,"material":material.material,"event":event,"stats":stats,"cue":cue})
	for strength in STRENGTHS122:
		var gains=[];var names=[]
		for spec in cases:
			if spec.strength==strength:gains.append(float(spec.cue.db));names.append(str(spec.cue.cue))
		check(gains.size()==3 and names.size()==3,"Each force tier contains all three materials")
		if gains.size()==3:check(gains[0]==gains[1] and gains[1]==gains[2],"Equal force uses equal requested gain across materials")
		check(names.size()==3 and names[0]!=names[1] and names[1]!=names[2] and names[0]!=names[2],"The material events select three distinct production streams")
	return cases

func record_anonymous122(spec:Dictionary,label:String)->void:
	battle_bank.stop_all()
	await real_wait(.23)
	check(AudioServer.get_driver_name()=="Dummy" and AudioServer.is_bus_mute(0),"Audition generation stays on Dummy with Master muted")
	var cue:Dictionary=spec.cue
	var stream=battle_bank.streams.get(str(cue.cue))
	check(stream is AudioStreamWAV,"Selected production cue has a WAV stream",{"clip":label})
	if not stream is AudioStreamWAV:return
	check(stream.get_meta("audio_origin","")=="baked" and stream.resource_path.begins_with(Bank.IMPACT_ASSET_DIR),"Audition uses shipped impact assets, never synthesis fallback",{"clip":label})
	check(stream.format==AudioStreamWAV.FORMAT_16_BITS and not stream.stereo and stream.mix_rate==44100,"Source is inspectable baked mono PCM",{"clip":label})
	var digest=source_digest122(stream)
	if pcm_sources122.has(spec.material):check(pcm_sources122[spec.material]==digest,"Each material keeps the same source variant across force tiers")
	else:pcm_sources122[spec.material]=digest
	var limited=battle_bank.limit_contact_group([cue])
	check(limited.size()==1,"One authored impact produces one bounded contact cue",{"clip":label})
	if limited.size()!=1:return
	var submitted:Dictionary=limited[0]
	check(submitted.cue==cue.cue and float(submitted.pitch)==float(cue.pitch),"Group budget preserves material and pitch",{"clip":label})
	check(absf(float(submitted.db)-float(cue.db))<.000001,"An isolated sample retains the production force gain",{"clip":label})
	recorder.set_recording_active(true)
	check(recorder.is_recording_active(),"Pre-mute Master recording started",{"clip":label})
	var started=Time.get_ticks_usec()
	await real_wait(LEAD_SECONDS122)
	var sent_at=(Time.get_ticks_usec()-started)/1000000.0
	battle_bank.play(str(submitted.cue),float(submitted.db),float(submitted.pitch))
	var selected_voices=0
	for voice in battle_bank.voices:
		if voice.playing and str(voice.get_meta("sfx_cue",""))==str(submitted.cue):
			selected_voices+=1
			check(voice.stream==stream and voice.bus==Mix122.EFFECTS and absf(voice.volume_db-float(submitted.db))<.000001 and absf(voice.pitch_scale-float(submitted.pitch))<.000001,"Actual voice uses the selected production stream, routing and gain",{"clip":label})
	check(selected_voices==1,"Exactly one impact voice starts",{"clip":label})
	var maximum_muted_meter=-200.0
	while (Time.get_ticks_usec()-started)/1000000.0<CAPTURE_SECONDS122:
		maximum_muted_meter=maxf(maximum_muted_meter,maxf(AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0)))
		await process_frame
	check(battle_bank.voices.all(func(voice):return not voice.playing),"Recording includes the complete impact tail",{"clip":label})
	battle_bank.stop_all()
	recorder.set_recording_active(false)
	await real_wait(.12)
	var recording=recorder.get_recording()
	check(recording is AudioStreamWAV,"AudioServer returns the actual mixed WAV",{"clip":label})
	if not recording is AudioStreamWAV:return
	var path=run_dir.path_join("listen/"+label+".wav")
	check(not FileAccess.file_exists(path),"Anonymous file is new",{"clip":label})
	if FileAccess.file_exists(path):return
	check(recording.save_to_wav(path)==OK,"Anonymous WAV was saved",{"clip":label})
	var measured=read_pcm_file(path)
	check(bool(measured.valid),"Saved audition is aligned 16-bit PCM",{"clip":label,"metrics":measured})
	if bool(measured.valid):
		check(float(measured.duration)>=1.2 and float(measured.duration)<=1.9,"Saved duration covers one impact and clean tail",{"clip":label,"metrics":measured})
		check(float(measured.peak)>.01 and float(measured.rms)>.0001 and int(measured.clipped_samples)==0 and int(measured.near_full_scale_samples)==0,"Recorded sample is non-silent and has unclipped headroom",{"clip":label,"metrics":measured})
		check(not recording_hashes122.has(measured.sha256),"Each recorded force/material example has distinct PCM evidence",{"clip":label})
		recording_hashes122[measured.sha256]=label
	check(maximum_muted_meter<=-90.0 and AudioServer.is_bus_mute(0),"Hardware-facing Master stayed silent throughout capture",{"clip":label,"maximum_meter_db":maximum_muted_meter})
	rows.append({"clip":label,"file":"listen/"+label+".wav","metrics":measured,"event_count":selected_voices,"master_muted":AudioServer.is_bus_mute(0),"maximum_post_mute_db":maximum_muted_meter})
	answer_rows122.append({"clip":label,"material":spec.material,"strength":spec.strength,"authored_event":spec.event,"defender_stats":spec.stats,
		"selected_cue":cue,"submitted_cue":submitted,"actual_event_seconds":sent_at,"source_path":stream.resource_path,"source_pcm_sha256":digest,"recording_sha256":measured.get("sha256","")})

func run()->void:
	var arguments=OS.get_cmdline_user_args()
	var seed_argument=""
	for arg in arguments:
		if arg.begins_with("--folder="):run_dir=arg.trim_prefix("--folder=").replace("\\","/").simplify_path()
		if arg.begins_with("--blind-seed="):seed_argument=arg.trim_prefix("--blind-seed=")
	var state=root.get_node_or_null("GameState")
	if state==null or not "--test-profile" in arguments or not str(state.save_path).contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or AudioServer.get_driver_name()!="Dummy" or DisplayServer.get_name()!="headless":
		push_error("Audition preparation requires protected headless QA with Dummy audio");quit(2);return
	if not run_dir.begins_with("E:/GALUMU/docs/development/logs/phys115-") or DirAccess.dir_exists_absolute(run_dir) or FileAccess.file_exists(run_dir):
		push_error("Provide a new protected-run --folder; preserve earlier audition files");quit(2);return
	if not seed_argument.is_empty() and not seed_argument.is_valid_int():
		push_error("Blind-order seed must be an integer");quit(2);return
	if DirAccess.make_dir_recursive_absolute(run_dir.path_join("listen"))!=OK or DirAccess.make_dir_recursive_absolute(run_dir.path_join("private"))!=OK:
		push_error("Cannot create separate listener and answer directories");quit(2);return
	state.save_path=run_dir.path_join("qa_profile.json");state.backup_path=run_dir.path_join("qa_backup.json")
	saved_mute=AudioServer.is_bus_mute(0);saved_volume=AudioServer.get_bus_volume_db(0)
	saved_bypass=AudioServer.is_bus_bypassing_effects(0);original_effect_count=AudioServer.get_bus_effect_count(0);master_modified=true
	AudioServer.set_bus_mute(0,true);AudioServer.set_bus_volume_db(0,0.0);AudioServer.set_bus_bypass_effects(0,false)
	Mix122.apply({"sound":true,"master_volume":1.0,"effects_volume":1.0,"music_volume":0.0,"ambience_volume":0.0})
	recorder=AudioEffectRecord.new();recorder.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0,recorder,original_effect_count)
	battle_bank=Bank.new();battle_bank.enabled=false;root.add_child(battle_bank);battle_bank.enabled=true
	var generated_before=Bank.contact_generation_count
	var cases=make_cases122()
	var rng=RandomNumberGenerator.new()
	if seed_argument.is_empty():rng.randomize()
	else:rng.seed=int(seed_argument)
	sequence_seed122=str(rng.seed)
	for index in range(cases.size()-1,0,-1):
		var other=rng.randi_range(0,index);var held=cases[index];cases[index]=cases[other];cases[other]=held
	for index in range(cases.size()):await record_anonymous122(cases[index],"A%02d" % (index+1))
	check(cases.size()==9 and answer_rows122.size()==9,"All nine anonymous examples were recorded")
	check(pcm_sources122.size()==3 and pcm_sources122.values()[0]!=pcm_sources122.values()[1] and pcm_sources122.values()[1]!=pcm_sources122.values()[2] and pcm_sources122.values()[0]!=pcm_sources122.values()[2],"Three materials use genuinely different baked PCM sources")
	check(Bank.contact_generation_count==generated_before,"Selecting and recording contacts did not synthesize new impact audio")
	await cleanup()
	write_text122(run_dir.path_join("listen/README.txt"),"三材质匿名试听材料\n\n尚未进行真人盲听，本目录没有任何受试者结论。\n请仅向参与者提供本 listen 目录，不提供上级报告或 private 答案。\n保持同一设备、音量与聆听距离；不要先讲解三种音色。每段先自由描述，再选择头盔、胸甲、盾牌或无法判断，最后分别记录把握程度与重量感。\n填写 response_template.csv 的空白项，不按文件编号猜材料。可按需要重听，并记录重听次数。\n这些是游戏当前音色在三档相同输入强度下的人工事件夹具，保留生产增益与音高；没有归一化、旁白、音乐或额外冲击层。它们不是自然对冲录音，也不代表真实历史材质实验。\n")
	var response="clip,first_description,material_guess,confidence_0_100,weight_1_5,replays,notes\n"
	for index in range(9):response+="A%02d,,,,,,\n" % (index+1)
	write_text122(run_dir.path_join("listen/response_template.csv"),response)
	var answers={"human_listening_status":"not_started","order_seed":sequence_seed122,"randomization":"Fisher-Yates using a private RandomNumberGenerator; seed stored only with answers",
		"strengths":STRENGTHS122,"fixed_variant":0,"common_gain_within_tier":true,"normalization":"none; production gain and pitch retained","answers":answer_rows122,
		"scope":"Authored hit events through production impact_cue, group budget and SoundBank.play. Not collision simulation, real-world material measurements or human responses."}
	write_text122(run_dir.path_join("private/answer_key.json"),JSON.stringify(answers,"\t"))
	var report={"passed":failures.is_empty(),"failures":failures,"rows":rows,"driver":AudioServer.get_driver_name(),"mix_rate":AudioServer.get_mix_rate(),"engine_pid":OS.get_process_id(),
		"human_listening_status":"not_started","participant_directory":"listen","do_not_share_with_participants":["private","report.json"],"answer_file":"private/answer_key.json",
		"version":ProjectSettings.get_setting("application/config/version"),"record_position":"AudioEffectRecord at the end of Master, before final Master mute; Dummy backend only",
		"scope":"Anonymous audition preparation and technical PCM/routing checks only. No OS input, audible playback, natural collision claim, blind-test result or player preference conclusion."}
	write_text122(run_dir.path_join("report.json"),JSON.stringify(report,"\t"))
	print("EXPERIENCE122_AUDIO clips=",answer_rows122.size()," passed=",failures.is_empty()," listening=not_started")
	quit(0 if failures.is_empty() else 1)
