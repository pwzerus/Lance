extends "test_feel120_play.gd"
## One natural Main/Battle match, bounded post-draw viewport capture.
## Real presentation timestamps, never MovieMaker or a substituted game clock.
const FRAME_LIMIT122=840
const RECORD_USECS122=35000000
const INTERVAL_USECS122=41667 # A 24 Hz wall-clock request schedule, not engine FPS.
const DISK_START_BYTES122=6*1024*1024*1024
const FRAME_BYTE_LIMIT122=4*1024*1024*1024
const DISK_RESERVE_BYTES122=2*1024*1024*1024
var pace122="held"
var kit122="starter"
var fixture_metadata122={}
var recording122=false
var first_usec122=-1
var next_usec122=0
var stop_usec122=-1
var stop_reason122=""
var actual_spur122=false
var saw_release122=false
var last_pass122=-1
var frame_rows122:Array=[]
var markers122:Array=[]
var journal122:FileAccess
var frame_bytes122=0
var capture_usec122=0
var maximum_capture_usec122=0
var result_captured122=false
var frame_folder122=""
var missed_slots122=0
var frame_disk122:DirAccess
var disk_available_at_start122=0

func reject122(message:String)->void:
	push_error(message)
	quit(2)

func run()->void:
	count=1
	var kit_arguments=0
	for argument in OS.get_cmdline_args():
		if argument in ["--write-movie","--fixed-fps"] or argument.begins_with("--write-movie=") or argument.begins_with("--fixed-fps="):
			reject122("Video122 requires the production real presentation clock, not MovieMaker/fixed-fps");return
	for argument in OS.get_cmdline_user_args():
		if argument=="--kit":
			reject122("Video122 kit requires --kit=starter|heavy|fast|balanced");return
		if argument.begins_with("--kit="):
			kit_arguments+=1
			kit122=argument.trim_prefix("--kit=")
		if argument.begins_with("--count=") and argument!="--count=1":
			reject122("Video122 records exactly one match per protected process");return
		if argument.begins_with("--solver=") or argument=="--review" or argument.begins_with("--mode="):
			reject122("Video122 uses the production solver, ordinary result screen, and first-index mode parity");return
		if argument.begins_with("--pace="):pace122=argument.trim_prefix("--pace=")
		if argument.begins_with("--strategy=") and argument.trim_prefix("--strategy=") not in ["head","body","opening"]:
			reject122("Video122 strategy must be head, body, or opening");return
		if argument.begins_with("--tier=") and argument.trim_prefix("--tier=") not in ["0","1","2","3"]:
			reject122("Video122 tier must be 0 through 3");return
	if pace122 not in ["held","cruise","late","release"]:
		reject122("Video122 pace must be held, cruise, late, or release");return
	if kit_arguments>1 or kit122 not in ["starter","heavy","fast","balanced"]:
		reject122("Video122 requires at most one kit: starter, heavy, fast, or balanced");return
	var state=root.get_node("GameState")
	var equipment=fixture_equipment120()
	for slot in equipment:
		var item=Catalogue.find(state.items,str(equipment[slot]))
		if item.is_empty() or str(item.get("slot",""))!=str(slot):
			reject122("Video122 kit contains missing or wrong-slot catalogue item: "+str(equipment[slot]));return
	await super.run()

func fixture_equipment120()->Dictionary:
	match kit122:
		"heavy":return {"armor":"de_armor_5","helmet":"de_helmet_5","horse":"horse_steady","lance":"de_lance_stout_5","shield":"de_shield_5","caparison":"caparison_none","crest":"crest_bend"}
		"fast":return {"armor":"fr_armor_0","helmet":"fr_helmet_0","horse":"horse_courser","lance":"fr_lance_light_0","shield":"fr_shield_0","caparison":"caparison_none","crest":"crest_bend"}
		"balanced":return {"armor":"eng_armor_2","helmet":"eng_helmet_2","horse":"horse_bay","lance":"eng_lance_long_2","shield":"eng_shield_2","caparison":"caparison_none","crest":"crest_bend"}
	return super.fixture_equipment120()

func configure_game(index:int,battle)->void:
	super.configure_game(index,battle)
	var equipment=root.get_node("GameState").profile.equipped.duplicate(true)
	var expected_coat={"starter":"flaxen","heavy":"grey","fast":"black","balanced":"bay"}[kit122]
	fixture_metadata122={"declared_kit":kit122,"requested_equipment":fixture_equipment120(),"actual_equipped":equipment,
		"expected_player_coat":expected_coat,"fighters":[],"scope":"QA profile equipment selected before Main creates the match. Actual initial fighter stats are observed, never overwritten; coats below are resolved model stats, not a human image judgment."}
	for side in range(battle.match_model.fighters.size()):
		var fighter:Dictionary=battle.match_model.fighters[side]
		fixture_metadata122.fighters.append({"side":side,"direction":fighter.direction,
			"actual_stats":fighter.stats.duplicate(true),"actual_coat":str(fighter.stats.get("horse_coat",""))})
	if equipment!=fixture_equipment120():failures.append("Video122 actual equipment differs from requested kit")
	if str(battle.match_model.fighters[0].stats.get("horse_coat",""))!=str(expected_coat):
		failures.append("Video122 player coat differs from the selected catalogue kit")
	# The inherited historical harness disables Main._process. Restore its
	# ordinary result transition; do not call show_result early or invent KO.
	main.set_process(true)
	frame_folder122=folder.path_join("frames")
	if DirAccess.make_dir_recursive_absolute(frame_folder122)!=OK:
		failures.append("Video122 could not create fresh frames directory");return
	frame_disk122=DirAccess.open(frame_folder122)
	disk_available_at_start122=frame_disk122.get_space_left() if frame_disk122!=null else 0
	if disk_available_at_start122<DISK_START_BYTES122:
		reject122("Video122 requires at least 6 GiB available disk before uncompressed capture");return
	journal122=FileAccess.open(folder.path_join("frames.jsonl"),FileAccess.WRITE)
	if journal122==null:
		failures.append("Video122 could not open frame journal");return
	recording122=true
	if not RenderingServer.frame_post_draw.is_connected(record_frame122):
		RenderingServer.frame_post_draw.connect(record_frame122)

func desired_spur122(battle)->bool:
	var model=battle.match_model
	if model.phase!="charge" or battle.is_finished:return false
	var gap=absf(float(model.fighters[1].x)-float(model.fighters[0].x))
	if model.pass_number!=last_pass122:
		last_pass122=model.pass_number;saw_release122=false
	match pace122:
		"cruise":return false
		"late":return gap<1850.0
		"release":
			if gap<2200.0:saw_release122=true
			return not saw_release122
	return true

func drive120()->void:
	var battle=watched120.get_ref() if watched120 else null
	# Keep inherited finite aiming/guard/lean input, but replace only its
	# automatic held-spur command with another actual mouse-button policy.
	spur_pressed120=true
	super.drive120()
	if not is_instance_valid(battle) or not battle.presentation_ready:return
	var desired=desired_spur122(battle)
	if desired!=actual_spur122:
		mouse_button120(MOUSE_BUTTON_LEFT,desired)
		actual_spur122=desired
	spur_pressed120=actual_spur122

func photo120(_battle,_key:String)->void:
	# Continuous capture replaces the inherited sparse approach/hit PNGs.
	photo_busy120=false

func capture(name:String)->void:
	# Preserve inherited fall/end checkpoints without another GPU readback.
	markers122.append({"name":name,"wall_usec":Time.get_ticks_usec(),"frame_count":frame_rows122.size()})

func fighter_frame122(fighter:Dictionary)->Dictionary:
	return {"direction":fighter.direction,"x":fighter.x,"speed":fighter.speed,"stamina":fighter.stamina,
		"boost":fighter.boost,"aim":fighter.aim,"guard":fighter.guard,"lean":fighter.lean,
		"hp":fighter.hp,"shield":fighter.shield,"broken":fighter.broken,"ko":fighter.ko,
		"unseated":fighter.get("unseated",false),"seat_support":fighter.get("seat_support",1.0)}

func write_bmp122(image:Image,path:String)->Dictionary:
	var begin=Time.get_ticks_usec()
	if image.get_format()!=Image.FORMAT_RGBA8:image.convert(Image.FORMAT_RGBA8)
	# Top-down BITMAPV4HEADER, BI_BITFIELDS. These masks describe Godot's
	# native RGBA bytes directly, avoiding a slow interpreted R/B swap loop.
	# No rescale, compression, colour conversion or second full-frame buffer.
	var pixels=image.get_data()
	if pixels.size()!=image.get_width()*image.get_height()*4:return {"error":ERR_INVALID_DATA,"pack_usec":Time.get_ticks_usec()-begin}
	var header=PackedByteArray();header.resize(122);header.fill(0)
	header[0]=66;header[1]=77 # BM
	header.encode_u32(2,122+pixels.size());header.encode_u32(10,122)
	header.encode_u32(14,108);header.encode_s32(18,image.get_width());header.encode_s32(22,-image.get_height())
	header.encode_u16(26,1);header.encode_u16(28,32);header.encode_u32(30,3);header.encode_u32(34,pixels.size())
	header.encode_u32(54,0x000000ff);header.encode_u32(58,0x0000ff00)
	header.encode_u32(62,0x00ff0000);header.encode_u32(66,0xff000000)
	header.encode_u32(70,0x73524742) # LCS_sRGB
	var pack_usec=Time.get_ticks_usec()-begin
	var output=FileAccess.open(path,FileAccess.WRITE)
	if output==null:return {"error":FileAccess.get_open_error(),"pack_usec":pack_usec}
	output.store_buffer(header);output.store_buffer(pixels)
	var error=output.get_error()
	var written=output.get_length()
	output.close()
	return {"error":error,"bytes":written,"expected_bytes":122+pixels.size(),"pack_usec":pack_usec,"total_usec":Time.get_ticks_usec()-begin}

func record_frame122()->void:
	if not recording122:return
	var battle=watched120.get_ref() if watched120 else null
	if not is_instance_valid(battle):stop_recording122("battle_removed",Time.get_ticks_usec());return
	var now=Time.get_ticks_usec()
	if first_usec122<0:first_usec122=now
	if now-first_usec122>=RECORD_USECS122:
		stop_recording122("35_second_capture_limit",now);return
	if frame_rows122.size()>=FRAME_LIMIT122:
		stop_recording122("840_frame_limit",now);return
	if now<next_usec122:return
	# Stay on the 24 Hz request grid. If the renderer misses slots, record
	# this actual frame once and skip those slots; never invent catch-up frames.
	var late_usec=0 if next_usec122==0 else now-next_usec122
	var missed=0 if next_usec122==0 else int(late_usec/INTERVAL_USECS122)
	missed_slots122+=missed
	next_usec122=now+INTERVAL_USECS122 if next_usec122==0 else next_usec122+(missed+1)*INTERVAL_USECS122
	var model=battle.match_model
	var filename="frames/frame_%04d.bmp" % frame_rows122.size()
	var row={"index":frame_rows122.size(),"file":filename,"wall_usec":now,"elapsed_usec":now-first_usec122,
		"model_time":model.time_elapsed,"time_scale":Engine.time_scale,"pass":model.pass_number,"phase":model.phase,
		"presentation_ready":battle.presentation_ready,"paused":battle.paused,"event_count":battle.exchange_log.size(),
		"event_last_index":battle.exchange_log.size()-1,"result_visible":main.result_visible,
		"request_lateness_usec":late_usec,"missed_sampling_slots":missed,
		"is_finished":battle.is_finished,"fighters":[fighter_frame122(model.fighters[0]),fighter_frame122(model.fighters[1])]}
	var image=root.get_texture().get_image()
	row.readback_usec=Time.get_ticks_usec()-now
	if image==null or image.is_empty():
		failures.append("Video122 empty viewport readback");stop_recording122("empty_image",Time.get_ticks_usec());return
	row.width=image.get_width();row.height=image.get_height()
	var expected_bytes=int(row.width)*int(row.height)*4+122
	if frame_bytes122+expected_bytes>FRAME_BYTE_LIMIT122:
		image=null;stop_recording122("4_gib_frame_budget",Time.get_ticks_usec());return
	if frame_disk122.get_space_left()<DISK_RESERVE_BYTES122+expected_bytes:
		image=null;stop_recording122("2_gib_disk_reserve",Time.get_ticks_usec());return
	var save_start=Time.get_ticks_usec()
	var result=write_bmp122(image,folder.path_join(filename))
	image=null # Never retain Image objects in frame metadata or an array.
	row.frame_write_usec=Time.get_ticks_usec()-save_start
	row.bmp_pack_usec=result.get("pack_usec",0)
	row.capture_usec=Time.get_ticks_usec()-now
	if int(result.error)!=OK or int(result.get("bytes",0))!=expected_bytes:
		failures.append("Video122 BMP write failed: "+filename);stop_recording122("bmp_write_failed",Time.get_ticks_usec());return
	row.bytes=result.bytes;frame_bytes122+=int(result.bytes)
	capture_usec122+=int(row.capture_usec)
	maximum_capture_usec122=maxi(maximum_capture_usec122,int(row.capture_usec))
	frame_rows122.append(row)
	journal122.store_line(JSON.stringify(row))
	if frame_rows122.size()%24==0:journal122.flush()
	if bool(row.result_visible):
		result_captured122=true
		stop_recording122("natural_result_frame",Time.get_ticks_usec())

func stop_recording122(reason:String,now:int)->void:
	if not recording122:return
	recording122=false;stop_reason122=reason;stop_usec122=now
	if journal122!=null:journal122.flush();journal122.close();journal122=null
	write_timing122()

func write_timing122()->void:
	var concat=FileAccess.open(folder.path_join("frames.ffconcat"),FileAccess.WRITE)
	if concat==null:failures.append("Video122 could not write frame timing manifest");return
	concat.store_line("ffconcat version 1.0")
	for index in range(frame_rows122.size()):
		concat.store_line("file '%s'" % frame_rows122[index].file)
		if index+1<frame_rows122.size():
			var duration=(int(frame_rows122[index+1].wall_usec)-int(frame_rows122[index].wall_usec))/1000000.0
			concat.store_line("duration %.9f" % duration)
	# No repeated final frame or invented tail. Raw microsecond timestamps in
	# frames.jsonl remain authoritative when inspecting the encoder timebase.
	concat.close()

func inspect_game(index:int,battle,row:Dictionary)->void:
	if recording122:stop_recording122("match_observation_finished",Time.get_ticks_usec())
	super.inspect_game(index,battle,row)
	row.control="Inherited finite aiming/guard/lean through engine input; actual left-button spur policy: "+pace122+". Audio Master muted."
	if frame_rows122.size()<2:failures.append("Video122 did not record two actual displayed frames")
	row.video122={"frames":frame_rows122.size(),"frame_journal":"frames.jsonl","concat_manifest":"frames.ffconcat",
		"first_display_usec":first_usec122,"last_display_usec":frame_rows122[-1].wall_usec if not frame_rows122.is_empty() else -1,
		"capture_stop_usec":stop_usec122,"stop_reason":stop_reason122,"result_captured":result_captured122,
		"recorded_through_settlement":result_captured122,"frame_bytes":frame_bytes122,"capture_total_usec":capture_usec122,
		"capture_max_usec":maximum_capture_usec122,"frame_limit":FRAME_LIMIT122,"requested_sampling_hz":24,
		"missed_sampling_slots":missed_slots122,"encoding_performed":false,
		"frame_format":"BMP V4, top-down, 32-bit BI_BITFIELDS, native RGBA8 bytes with explicit channel masks, sRGB",
		"disk_available_at_start":disk_available_at_start122,"required_start_disk":DISK_START_BYTES122,
		"frame_byte_limit":FRAME_BYTE_LIMIT122,"minimum_disk_reserve":DISK_RESERVE_BYTES122,
		"capture_budget_seconds":35,"pace":pace122,"mode":row.mode,"tier":tier120,"strategy":strategy120,"brace":brace120,
		"kit":kit122,"fixture":fixture_metadata122,
		"game_index":index,"model_rng_seed_after_initialization":12001+index,"ai_rng_seed_after_initialization":12432+index,
		"equipped":root.get_node("GameState").profile.equipped.duplicate(true),"markers":markers122,
		"raw_events":battle.exchange_log.duplicate(true),"recorded_event_count":frame_rows122[-1].event_count if not frame_rows122.is_empty() else 0,
		"limits":"One real rendered match, <=35 wall seconds/840 full-resolution BMPs/4 GiB frame files. At least 6 GiB free disk before capture, 2 GiB retained during it. Post-draw wall timestamps precede readback. Recording still has measured overhead and is not an uninstrumented performance benchmark. No retiming, frame interpolation, inserted hits, damage, KO or forced result. A budget-limited recording is incomplete coverage even when the natural match later finishes. Audio is muted and not recorded. Human motion/impact judgment is still required."}

func control_scope120()->String:
	return super.control_scope120()+" Bounded single-match post-draw recording, actual wall-clock timestamps, normal Main result transition. Kit "+kit122+" is equipped before match creation; optional spur pace uses actual input only. No fixed-fps or MovieMaker; no normal-speed quality or human readability claim. See video122 capture overhead and coverage."
