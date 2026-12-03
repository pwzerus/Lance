extends "test_experience122_honors.gd"
## Authored result/old-save UI fixtures, never naturally earned campaign wins.
## --capture-baseline --report=NEW.json works BEFORE the proposed UI patch.
## After applying it: --reference=BASELINE.json with --rules-only --report=NEW,
## or protected isolated GPU --folder=NEW [--compact]. No production mutation.
const CatalogueGrowth122=preload("res://scripts/core/catalogue.gd")
const GROWTH_SOURCES122 = [
	"res://scripts/core/catalogue.gd", "res://scripts/core/game_state.gd",
	"res://scripts/core/opponent_ai.gd", "res://scripts/core/joust_match.gd",
	"res://scripts/core/horse_condition.gd", "res://scripts/core/rider_condition.gd",
	"res://scripts/core/mounted_body115.gd", "res://scripts/core/rider_rig115.gd",
	"res://scripts/visual/rider_body114.gd", "res://scripts/visual/horse_gait.gd",
	"res://scripts/core/campaign_honors122.gd", "res://scripts/ui/equipment_comparison.gd",
	"res://data/equipment.json", "res://data/equipment_expansion.json",
	"res://data/equipment_weights_v066.json", "res://data/helmet_vision_v090.json",
	"res://data/history_v051_en_fr.json", "res://data/history_v051_de_it.json",
	"res://data/caparisons_v066.json", "res://data/crests_v093.json"]
var reference_path_growth122 = ""
var capture_baseline_growth122 = false
var equivalence_growth122: Dictionary = {}
var notice_cases_growth122: Array = []
var layout_growth122: Array = []
var pending_layout_growth122: Array = []

func serialized_growth122(value: Variant) -> Variant:
	# Baseline98 was written with Godot's default JSON float precision. Apply
	# that SAME single write/read boundary to current data, never to the saved
	# reference again. This is exact serialized equivalence, not float epsilon
	# or a claim that the original (unrecorded) binary float bits are equal.
	return JSON.parse_string(JSON.stringify(value,"\t"))

func serialization_rules_growth122() -> void:
	var original={"values":[1.0,2.0],"flag":true,"nested":{"name":"unchanged"}}
	var serialized=serialized_growth122(original)
	check(json_differences122(serialized,original).is_empty(),"Serialization keeps ordered values, booleans and nested keys")
	check(not json_differences122(serialized_growth122({"value":1.0000001}),serialized_growth122({"value":1.0})).is_empty(),"Serialized comparison rejects a changed representable numeric value without epsilon")
	check(not json_differences122(serialized_growth122({"values":[2,1]}),serialized_growth122({"values":[1,2]})).is_empty(),"Serialization cannot hide reordered equipment/progress")
	check(not json_differences122(serialized_growth122({"flag":1}),serialized_growth122({"flag":true})).is_empty(),"Serialization cannot hide a changed boolean type")
	check(not json_differences122(serialized_growth122({"nested":{}}),serialized_growth122({"nested":{"name":"unchanged"}})).is_empty(),"Serialization cannot hide missing nested fields")
	check(not json_differences122(serialized_growth122({"name":"changed"}),serialized_growth122({"name":"unchanged"})).is_empty(),"Serialization cannot hide unapproved labels or equipment IDs")

func snapshot_growth122() -> Dictionary:
	var levels: Array = []
	for number in range(1,Campaign122.COUNT+1):
		levels.append(Campaign122.build(state.items,number).duplicate(true))
	var sources: Dictionary = {}
	for path in GROWTH_SOURCES122:
		sources[path]=FileAccess.get_sha256(path)
		check(not str(sources[path]).is_empty(),"Baseline includes a readable source: "+path)
	return {"purpose":"growth_ui122_prepatch_baseline", "levels":levels,
		"catalogue":state.items.duplicate(true), "gameplay_sources":sources,
		"campaign_sha256":FileAccess.get_sha256("res://scripts/core/campaign.gd"),
		"main_sha256":FileAccess.get_sha256("res://scripts/main.gd"),
		"project_sha256":FileAccess.get_sha256("res://project.godot")}

func equivalence_rules_growth122() -> void:
	var reference = JSON.parse_string(FileAccess.get_file_as_string(reference_path_growth122))
	check(reference is Dictionary and reference.get("purpose","")=="growth_ui122_prepatch_baseline","Reference is an explicit captured pre-patch baseline")
	if not reference is Dictionary or not reference.has("levels"): return
	check(reference.get("passed",false)==true and reference.get("failures",["missing"]).is_empty(),"Reference capture completed without failures")
	var before: Array = reference.levels
	check(before.size()==80,"Pre-patch reference includes all 80 real encounter definitions")
	if before.size()!=80: return
	var now = snapshot_growth122()
	var expected: Array = before.duplicate(true)
	check(str(expected[38].archetype_name)=="猎首者","Reference contains the original level 39 display label")
	expected[38].archetype_name="高低枪教习"
	serialization_rules_growth122()
	var raw_config_differences = json_differences122(now.levels,expected)
	var raw_catalogue_differences = json_differences122(now.catalogue,reference.catalogue)
	for difference in raw_config_differences+raw_catalogue_differences:
		check(str(difference).ends_with(": numeric value"),"The serialization boundary must not hide a non-numeric runtime difference: "+str(difference))
	var serialized_now: Dictionary = serialized_growth122(now)
	var config_differences = json_differences122(serialized_now.levels,expected)
	var catalogue_differences = json_differences122(serialized_now.catalogue,reference.catalogue)
	var source_differences = json_differences122(now.gameplay_sources,reference.gameplay_sources)
	check(config_differences.is_empty(),"All 80 serialized gameplay/identity/reward definitions equal baseline except the explicit level 39 label: "+str(config_differences))
	check(catalogue_differences.is_empty(),"Every serialized catalogue item, price, gate, weight and stat equals the baseline")
	check(source_differences.is_empty(),"Combat/AI/economy/horse/body sources remain exactly frozen")
	check(now.project_sha256==reference.project_sha256,"Project settings remain exactly frozen")
	# Read raw UTF-8 bytes, retaining CRLF. Reversing this one reviewed line
	# must recover the ORIGINAL file hash, so JSON precision cannot conceal
	# any AI coefficient, formula, reward or other campaign source change.
	var campaign_text = FileAccess.get_file_as_bytes("res://scripts/core/campaign.gd").get_string_from_utf8()
	var edited_line = "\tif n<=40 and kind==\"headhunter\":role_name=\"高低枪教习\""
	var original_line = "\tif n<=20 and kind==\"headhunter\":role_name=\"高低枪教习\""
	var edited_line_count = campaign_text.count(edited_line)
	var restored_campaign_sha = campaign_text.replace(edited_line,original_line).sha256_text()
	check(edited_line_count==1,"Exactly one reviewed campaign display condition is present")
	check(restored_campaign_sha==str(reference.campaign_sha256),"Reversing only the reviewed display line recovers the original campaign byte hash")
	check(Campaign122.level(state.items,81).is_empty(),"Display-only changes do not add level 81")
	equivalence_growth122={"reference":reference_path_growth122,"reference_sha256":FileAccess.get_sha256(reference_path_growth122),
		"allowed_change":{"level":39,"field":"archetype_name","before":"猎首者","after":"高低枪教习"},
		"configuration_differences":config_differences,"catalogue_differences":catalogue_differences,"source_differences":source_differences,
		"comparison":"Exact semantic equality after one default-precision JSON write/read of current data, matching baseline98; no epsilon. Not binary-float equality.",
		"raw_runtime_vs_serialized_configuration_differences":raw_config_differences,
		"raw_runtime_vs_serialized_catalogue_differences":raw_catalogue_differences,
		"campaign_source_proof":{"edited_line_count":edited_line_count,"reverse_only_display_line_sha256":restored_campaign_sha,
			"equals_original_byte_hash":restored_campaign_sha==str(reference.campaign_sha256)},
		"before_campaign_sha256":reference.campaign_sha256,"after_campaign_sha256":now.campaign_sha256,
		"before_main_sha256":reference.main_sha256,"after_main_sha256":now.main_sha256,
		"scope":"Explicit serialized configuration equivalence plus exact gameplay-source hashes for this reviewed UI patch. Baseline JSON did not preserve all binary float bits. Not exact final-source replay of earlier natural gameplay or frame timing."}

func notice_case_growth122(label: String, before_renown: int, earned: int, expected: bool, options: Dictionary = {}) -> void:
	state.profile=state.default_profile()
	state.profile.settings.sound=false
	state.profile.renown=before_renown+earned
	state.profile_save_pending=bool(options.get("pending",false))
	main.current_level={"number":int(options.get("level",3))}
	main.practice_match=bool(options.get("practice",false))
	main.reward={"level":int(options.get("receipt_level",3)),"first_clear":bool(options.get("first_clear",true)),"renown":earned,"coins":144}
	if options.get("free",false):main.current_level={}
	if options.get("duplicate",false):main.reward={}
	if options.get("owned",false):
		for item in state.items:
			var gate=CatalogueGrowth122.required_renown(item)
			if before_renown<gate and gate<=int(state.profile.renown) and item.id not in state.profile.owned:
				state.profile.owned.append(item.id)
	var profile_before=state.profile.duplicate(true)
	var keys_before=state.profile.keys()
	var actual=bool(main.call("_new_equipment_available122",bool(options.get("won",true))))
	check(actual==expected,label)
	check(state.profile==profile_before and state.profile.keys()==keys_before,"Notice query never changes currency, inventory or save schema: "+label)
	notice_cases_growth122.append({"label":label,"before_renown":before_renown,"earned":earned,"expected":expected,"actual":actual,"options":options})

func notice_rules_growth122() -> void:
	main=load("res://scenes/main.tscn").instantiate()
	check(main.has_method("_new_equipment_available122"),"Apply the reviewed proposal before notice acceptance; baseline capture does not need it")
	if not main.has_method("_new_equipment_available122"):
		main.free();main=null;return
	var saved_profile=state.profile.duplicate(true)
	var saved_pending=state.profile_save_pending
	notice_case_growth122("Item gate inside the initial era is visible",2,1,true)
	notice_case_growth122("Era gate uses the existing catalogue requirement",5,1,true)
	notice_case_growth122("Crossing several item requirements still yields one callout",7,3,true)
	notice_case_growth122("Late highest item gate is represented",51,1,true)
	notice_case_growth122("Ordinary renown with no newly crossed gate gives no callout",3,1,false)
	notice_case_growth122("No new gates after the highest tier",53,3,false)
	notice_case_growth122("Replay without renown gives no prompt",2,0,false,{"first_clear":false})
	notice_case_growth122("A non-first-clear receipt cannot claim a new campaign unlock",2,1,false,{"first_clear":false})
	notice_case_growth122("Duplicate award callback gives no prompt",2,1,false,{"duplicate":true})
	notice_case_growth122("Loss gives no prompt",2,1,false,{"won":false})
	notice_case_growth122("Practice gives no prompt",2,1,false,{"practice":true})
	notice_case_growth122("This campaign-only notice does not invent a free-duel receipt",2,1,false,{"free":true})
	notice_case_growth122("Receipt must belong to this level",2,1,false,{"receipt_level":4})
	notice_case_growth122("Unpersisted result keeps the save warning instead",2,1,false,{"pending":true})
	notice_case_growth122("An old collection already owning all newly eligible items is not new",2,1,false,{"owned":true})
	state.profile=saved_profile;state.profile_save_pending=saved_pending
	main.free();main=null

func prepare_profile_growth122(cleared: int, renown: int) -> void:
	state.profile=state.default_profile()
	state.profile.settings.sound=false
	state.profile.settings.mouse_only=false
	state.profile.campaign_cleared=range(1,cleared+1)
	state.profile.matches=cleared;state.profile.wins=cleared;state.profile.renown=renown
	state.profile_save_pending=false;state.profile_save_error="";state.session_awarded.clear()
	check(state.save_profile(),"Save authored isolated result fixture")

func show_result_growth122(number: int, winner: int, session: String) -> void:
	main._clear_screen()
	main.current_level=Campaign122.level(state.items,number)
	main.current_mode=str(main.current_level.mode);main.practice_match=false;main.active_guide=null
	main.session_id=session;main.page="battle"
	main._on_match_finished({"winner":winner,"reason":"score","passes":3,"player_score":6 if winner==0 else 1,"enemy_score":1 if winner==0 else 6})
	main.show_result()

func visible_notice_growth122() -> Button:
	return main.screen.find_child("NewEquipmentNotice122",true,false) as Button

func layout_check_growth122(label: String, expected: bool) -> void:
	var notice=visible_notice_growth122()
	check((notice!=null)==expected,"Notice visibility: "+label)
	if not notice:return
	check(not notice.disabled,"New equipment action is enabled: "+label)
	var rect=notice.get_global_rect()
	var panel=notice.get_parent() as Control
	check(panel.get_global_rect().encloses(rect),"Notice fits inside the result panel: "+label)
	check(not rect.intersects(main.result_progress.get_global_rect()),"Notice does not overlap advice/honor: "+label)
	check(not rect.intersects(main.result_rewards.get_global_rect()),"Notice does not overlap reward: "+label)
	for button in buttons(panel):
		if button!=notice:check(not rect.intersects(button.get_global_rect()),"Notice does not overlap a result action: "+label+"/"+button.text)
	for entry in labels(panel):
		var label_rect=Rect2(float(entry.x),float(entry.y),float(entry.w),float(entry.h))
		check(not rect.intersects(label_rect),"Notice does not overlap visible result text: "+label+"/"+str(entry.text))
	var font=notice.get_theme_font("font")
	var text_width=font.get_string_size(notice.text,HORIZONTAL_ALIGNMENT_LEFT,-1,notice.get_theme_font_size("font_size")).x
	check(text_width+36<=notice.size.x,"One short callout fits its actual font width: "+label)
	layout_growth122.append({"label":label,"notice":str(rect),"advice":str(main.result_progress.get_global_rect()),
		"advice_lines":main.result_progress.get_line_count(),"text":notice.text,"font_width":text_width})

func toggle_details_growth122() -> void:
	var event=InputEventKey.new();event.keycode=KEY_H;event.physical_keycode=KEY_H;event.pressed=true
	main._unhandled_input(event)
	for frame in range(4):await process_frame

func pending_layout_check_growth122(label: String) -> void:
	var warning=main.screen.find_child("PendingRewardSave",true,false) as Label
	check(warning!=null,"Pending-save warning is present: "+label)
	check(visible_notice_growth122()==null,"Saving has priority over the equipment notice: "+label)
	if not warning:return
	var panel=warning.get_parent() as Control
	var warning_rect=warning.get_global_rect()
	var advice_rect=main.result_progress.get_global_rect()
	check(panel.get_global_rect().encloses(warning_rect),"Save status remains inside the result panel: "+label)
	check(not warning_rect.intersects(advice_rect),"Save status does not overlap two-line advice or details: "+label)
	var retry: Button = null
	for button in buttons(panel):
		check(not warning_rect.intersects(button.get_global_rect()),"Save status does not overlap a result action: "+label+"/"+button.text)
		if button.text=="重试保存":retry=button
	check(retry!=null and not retry.disabled,"Retry-save action remains enabled: "+label)
	if retry:
		check(panel.get_global_rect().encloses(retry.get_global_rect()),"Retry action remains inside panel: "+label)
		check(not retry.get_global_rect().intersects(advice_rect),"Retry action does not overlap advice or details: "+label)
		for button in buttons(panel):
			if button!=retry:check(not retry.get_global_rect().intersects(button.get_global_rect()),"Retry does not overlap another action: "+label+"/"+button.text)
	for entry in labels(panel):
		var label_rect=Rect2(float(entry.x),float(entry.y),float(entry.w),float(entry.h))
		if label_rect==warning_rect:continue
		check(not warning_rect.intersects(label_rect),"Save status does not overlap visible text: "+label)
		if retry:check(not retry.get_global_rect().intersects(label_rect),"Retry action does not overlap visible text: "+label)
	pending_layout_growth122.append({"label":label,"warning":str(warning_rect),"advice":str(advice_rect),
		"retry":str(retry.get_global_rect()) if retry else "missing","text":warning.text,"advice_text":main.result_progress.text})

func ui_growth122() -> void:
	state.save_path=folder+"/qa_profile.json";state.backup_path=folder+"/qa_backup.json"
	prepare_profile_growth122(2,2)
	AudioServer.set_bus_mute(0,true);root.size=Vector2i(960,540) if compact else Vector2i(1280,720)
	main=load("res://scenes/main.tscn").instantiate();root.add_child(main);current_scene=main
	for frame in range(6):await process_frame
	var before=state.profile.duplicate(true)
	show_result_growth122(3,0,"growth-ui122-first-3")
	await capture("01_item_gate_result")
	layout_check_growth122("first existing item gate",true)
	check(state.profile.coins==int(before.coins)+Campaign122.reward_coins(3,false) and state.profile.renown==3,"The notice adds no currency beyond the existing first-clear reward")
	check(state.profile.owned==before.owned and state.profile.equipped==before.equipped and state.profile.keys().size()==before.keys().size(),"The notice grants no items, flags or automatic equipment")
	var once=state.profile.duplicate(true)
	# Authored two-line text stresses the existing advice slot without altering
	# any real outcome. The image is labelled as a layout fixture, not gameplay.
	main.result_progress.text="先看清来枪，再提前准备盾位。\n稳住鞍座支撑后，瞄准未受保护的部位。"
	await capture("02_authored_two_line_advice")
	check(main.result_progress.get_line_count()==2,"Two-line layout stress is actually two lines")
	layout_check_growth122("authored two-line advice",true)
	await toggle_details_growth122()
	await capture("03_details_with_notice")
	layout_check_growth122("H detail text",true)
	await toggle_details_growth122()
	var notice=visible_notice_growth122()
	if notice:notice.pressed.emit()
	for frame in range(30):await process_frame
	await capture("04_notice_opens_armory")
	check(main.page=="armory" and not is_instance_valid(main.battle),"Existing armory business flow opens from the short callout")
	check(state.profile==once,"Opening the armory does not buy/equip or award again")
	show_result_growth122(3,0,"growth-ui122-first-3")
	await capture("05_duplicate_no_notice")
	layout_check_growth122("duplicate callback",false)
	check(main.reward.is_empty() and state.profile==once,"Duplicate callback remains economically idempotent")
	show_result_growth122(3,0,"growth-ui122-replay-3")
	await capture("06_replay_no_notice")
	layout_check_growth122("normal replay",false)
	check(state.profile.renown==3 and state.profile.coins==int(once.coins)+Campaign122.replay_coins(3,false),"Replay keeps quarter-purse and no new renown")
	prepare_profile_growth122(39,45)
	show_result_growth122(40,0,"growth-ui122-first-40")
	await capture("07_honor_and_era_gate")
	check(main.result_progress.get_meta("chapter_honor","")==Honors122.title(3),"A real chapter-completion receipt keeps the honor text")
	layout_check_growth122("chapter honor and era gate",true)
	# Model the existing pending-save presentation, not a forced disk failure.
	main._clear_screen();state.profile_save_pending=true;main.show_result()
	await capture("08_pending_save_no_notice")
	layout_check_growth122("pending save",false)
	check(main.screen.find_child("PendingRewardSave",true,false)!=null,"Pending-save warning remains visible")
	pending_layout_check_growth122("chapter honor with pending save")
	# Non-chapter layout fixture using the ACTUAL production explanation for
	# an authored shield contact, not a naturally played hit or disk failure.
	state.profile_save_pending=false
	prepare_profile_growth122(2,2)
	show_result_growth122(3,1,"growth-ui122-pending-shield")
	main._clear_screen();state.profile_save_pending=true;main.show_result()
	var shield_events=[{"type":"hit","attacker":1,"defender":0,"zone":"shield","impulse":60.0,"damage":2.0}]
	var shield_advice=preload("res://scripts/ui/combat_report.gd").next_action(shield_events,false,main.pending_result)
	main.result_progress.text=shield_advice
	main.result_progress.set_meta("normal_text",shield_advice)
	await capture("09_pending_production_shield_advice")
	check(shield_advice.contains("受击可能带偏枪线") and main.result_progress.get_line_count()==2,"Non-chapter fixture uses the actual new two-line shield advice")
	pending_layout_check_growth122("production two-line shield advice with pending save")
	await toggle_details_growth122()
	await capture("10_pending_details")
	pending_layout_check_growth122("pending save while H details are visible")
	await toggle_details_growth122()
	check(main.result_progress.text==shield_advice,"Returning from H retains the actual shield advice")
	# Presentation-only failed-retry text. Do not claim an actual filesystem
	# error or emit the retry signal, which would normally save successfully.
	var pending_warning=main.screen.find_child("PendingRewardSave",true,false) as Label
	if pending_warning:pending_warning.text="仍未保存，请检查磁盘空间或写入权限。"
	await capture("11_authored_retry_failure_text")
	pending_layout_check_growth122("authored longer failed-retry text with two-line advice")
	check(state.profile_save_pending,"Authored retry presentation does not claim saved progress")
	state.profile_save_pending=false
	prepare_profile_growth122(38,44)
	main.show_levels(3)
	await capture("12_level39_label")
	var has_correct_name=false
	for line in labels(main.screen):
		if str(line.text).contains("高低枪教习"):has_correct_name=true
	check(has_correct_name,"Actual chapter screen shows the truthful level 39 teaching label")
	check(Campaign122.level(state.items,25).archetype_name=="诡枪" and Campaign122.level(state.items,32).archetype_name=="诡枪","Genuine early changes keep the trickster identity")
	main.sounds.set_enabled(false);main.sounds.stop_all();main.queue_free();await process_frame

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--report="):report_path122=arg.trim_prefix("--report=")
		if arg.begins_with("--reference="):reference_path_growth122=arg.trim_prefix("--reference=")
		if arg=="--capture-baseline":capture_baseline_growth122=true
		if arg=="--rules-only":rules_only122=true
		if arg=="--compact":compact=true
	state=root.get_node("GameState")
	if not "--test-profile" in OS.get_cmdline_user_args() or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():quit(2);return
	if capture_baseline_growth122:
		if report_path122.is_empty() or FileAccess.file_exists(report_path122):quit(2);return
		var baseline=snapshot_growth122()
		baseline.passed=failures.is_empty()
		baseline.failures=failures.duplicate()
		baseline.scope="Read-only engine enumeration of all 80 current configurations and catalogue/source baseline. No new UI, natural match, profile write or acceptance claim."
		var output=FileAccess.open(report_path122,FileAccess.WRITE)
		if output==null:quit(2);return
		output.store_string(JSON.stringify(baseline,"\t"));output.close()
		print("GROWTH_UI122_BASELINE_CAPTURED ",failures);quit(0 if failures.is_empty() else 1);return
	if reference_path_growth122.is_empty() or not FileAccess.file_exists(reference_path_growth122):quit(2);return
	if rules_only122:
		if report_path122.is_empty() or FileAccess.file_exists(report_path122):quit(2);return
	else:
		if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless":quit(2);return
		DirAccess.make_dir_recursive_absolute(folder);report_path122=folder+"/report.json"
	equivalence_rules_growth122()
	notice_rules_growth122()
	if not rules_only122 and failures.is_empty():await ui_growth122()
	var report={"passed":failures.is_empty(),"failures":failures,"rules_only":rules_only122,"equivalence":equivalence_growth122,
		"notice_cases":notice_cases_growth122,"layout":layout_growth122,"pending_layout":pending_layout_growth122,"captures":captures,
		"scope":"Reviewed display-only patch: exact serialized configuration equivalence and exact gameplay-source hashes plus authored isolated result/award UI fixtures, optional actual GPU images and menu signal navigation. Pending-save and retry-error text are authored presentation fixtures, not actual disk failure or retry-success testing. No binary-float equality, natural campaign victories, OS input, human understanding or post-patch FPS acceptance."}
	var output=FileAccess.open(report_path122,FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify(report,"\t"));output.close()
	print("GROWTH_UI122 ",failures);quit(0 if failures.is_empty() else 1)
