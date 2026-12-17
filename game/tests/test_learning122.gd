extends SceneTree
## Tutorial-state event fixtures and QA-save integration. This does not prove
## novice understanding or replace the real-time test_guide087 GPU/input run.
const Model = preload("res://scripts/core/joust_match.gd")
const Guide = preload("res://scripts/core/practice_guide.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const OUTGOING = {"type":"hit","attacker":0,"defender":1,"zone":"body","damage":25.0,"impulse":40.0,"glanced":false,"support":.9}
const BLOCK = {"type":"hit","attacker":1,"defender":0,"zone":"shield","damage":2.0,"impulse":36.0,"glanced":false}
var failures: Array = []
var checks = 0
var stats: Dictionary = {}

func _initialize() -> void: call_deferred("run")
func check(value: bool, reason: String) -> void:
	checks += 1
	if not value: failures.append(reason)

func fighter_fixture() -> Dictionary:
	var model = Model.new("arena",stats,stats,12201)
	var fighter: Dictionary = model.fighters[0].duplicate(true)
	fighter.lean=.55
	fighter.seat_support=1.0
	return fighter

func support_lesson(fighter: Dictionary, first_step: int = 0) -> Guide:
	var lesson = Guide.new()
	lesson.step=6
	lesson.first_step=first_step
	lesson.observe(fighter,"charge",.01,{},[OUTGOING.duplicate(true)])
	check(lesson.step==7,"Real clean-hit fixture did not reach support lesson")
	return lesson

func run() -> void:
	var path = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="): path=arg.trim_prefix("--report=")
	var state = root.get_node("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or not "qa_" in state.save_path or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty(): quit(2); return
	var qa_save = path.get_base_dir().path_join("qa_learning122.json")
	var qa_backup = path.get_base_dir().path_join("qa_learning122.backup.json")
	if FileAccess.file_exists(qa_save) or FileAccess.file_exists(qa_backup): quit(2); return
	stats=Catalogue.stats(state.items,state.default_profile().equipped)
	var fighter=fighter_fixture()
	var lesson=support_lesson(fighter)
	lesson.observe(fighter,"charge",.01,{},[BLOCK.duplicate(true)])
	check(not lesson.complete() and lesson.block_pending,"Interception prematurely completed support training")
	for _i in range(8): lesson.observe(fighter,"charge",.5,{},[])
	check(not lesson.complete(),"Elapsed time without a completed exchange proved support")
	# Zero simulation time must not consume a turn or a queued contact.
	# Actual pause/resume is covered by test_guide087 --resume-test.
	lesson.observe(fighter,"turn",0.0,{},[])
	check(not lesson.complete() and lesson.block_pending,"Zero-time pause snapshot advanced the lesson")
	lesson.observe(fighter,"turn",.01,{},[])
	check(lesson.combat_verified(),"Surviving a supported exchange did not complete attack/block training")

	fighter=fighter_fixture()
	lesson=support_lesson(fighter)
	fighter.ko=true; fighter.unseated=true
	lesson.observe(fighter,"ended",.01,{},[BLOCK.duplicate(true)])
	lesson.finish_attempt(fighter)
	check(not lesson.complete() and not lesson.block_pending,"KO during interception passed support training")
	check("未稳住" in lesson.instruction(),"Failed support gives no actionable explanation")

	fighter=fighter_fixture()
	lesson=support_lesson(fighter)
	lesson.observe(fighter,"charge",.01,{},[BLOCK.duplicate(true)])
	fighter.ko=true; fighter.unseated=true
	lesson.observe(fighter,"ended",.01,{},[])
	lesson.finish_attempt(fighter)
	check(not lesson.complete(),"Delayed physical ejection was counted as a supported block")

	fighter=fighter_fixture()
	lesson=support_lesson(fighter)
	fighter.lean=0.0
	lesson.observe(fighter,"charge",.01,{},[BLOCK.duplicate(true)])
	fighter.lean=.55
	lesson.observe(fighter,"turn",.01,{},[])
	check(not lesson.complete() and not lesson.block_pending,"Leaning only after interception passed anticipatory support")

	fighter=fighter_fixture()
	lesson=support_lesson(fighter)
	lesson.observe(fighter,"charge",.01,{},[BLOCK.duplicate(true)])
	fighter.seat_support=.2
	lesson.observe(fighter,"turn",.01,{},[])
	check(not lesson.complete(),"Unrecovered seat support passed on turn entry")
	fighter.seat_support=.9
	lesson.observe(fighter,"turn",.01,{},[])
	check(lesson.complete(),"Recovery during the actual ride-out was ignored")

	fighter=fighter_fixture()
	lesson=support_lesson(fighter)
	lesson.observe(fighter,"charge",.01,{},[BLOCK.duplicate(true)])
	fighter.seat_support=.2
	lesson.observe(fighter,"turn",.01,{},[])
	fighter.seat_support=1.0
	lesson.observe(fighter,"ready",.01,{},[])
	lesson.finish_attempt(fighter)
	check(not lesson.complete() and not lesson.block_pending,"Reracking retroactively converted a failed block into success")

	fighter=fighter_fixture()
	lesson=support_lesson(fighter)
	lesson.observe(fighter,"charge",.01,{},[BLOCK.duplicate(true)])
	lesson.begin_attempt(fighter)
	lesson.observe(fighter,"turn",.01,{},[])
	check(not lesson.complete(),"Restart inherited a pending block without a new interception")

	lesson=Guide.new(); lesson.step=6
	for touch in [false,true]:
		check("留力冲刺" in lesson.instruction(false,false,touch,2300,100),"Lesson starts the sprint too early")
		check("现在按住催马" in lesson.instruction(false,false,touch,1320,80),"Final approach has no timing cue")
		check("马力不足" in lesson.instruction(false,false,touch,1320,0),"Empty mount received full-speed advice")
		check("稳住枪线" in lesson.instruction(false,false,touch,480,52),"Late approach lost the aim cue")
	check(lesson.step==6 and lesson.last_solid.is_empty(),"Reading the timing cue advanced the lesson")
	lesson.observe(fighter,"charge",.01,{},[{"type":"hit","attacker":0,"zone":"head","glanced":true,"damage":0.0}])
	check(lesson.step==6 and "擦过" in lesson.instruction(),"A glance completed clean-hit training or lost its reason")
	lesson.observe(fighter,"charge",.01,{},[{"type":"hit","attacker":0,"zone":"body","glanced":false,"damage":8.0,"support":.4}])
	check(lesson.step==6 and "未稳住" in lesson.instruction(),"Unstable contact lacked a control correction")
	lesson.observe(fighter,"charge",.01,{},[{"type":"hit","attacker":0,"zone":"body","glanced":false,"damage":8.0,"support":.9}])
	check(lesson.step==6 and "轻触" in lesson.instruction(),"Protected light contact was mislabeled or unexplained")
	for zone in ["shield","head","leg"]:
		var other_target=OUTGOING.duplicate(true);other_target.zone=zone
		lesson.observe(fighter,"charge",.01,{},[other_target])
		check(lesson.step==6 and lesson.last_solid.is_empty(),"A clean %s contact bypassed the exposed torso lesson" % zone)
		check("胸腹" in lesson.instruction(),"Other valid targets did not explain the current lesson goal")
		if zone=="shield":check("有效命中盾牌" in lesson.instruction(),"Valid shield impact was taught as invalid combat")
	var flank=OUTGOING.duplicate(true);flank.zone="flank"
	lesson.observe(fighter,"charge",.01,{},[flank])
	check(lesson.step==7 and lesson.last_solid.zone=="flank","Exposed abdominal solid hit did not complete the torso lesson")
	check("下一轮" in lesson.instruction(false,true) and "本轮教练收枪" in lesson.instruction(false,true),"Waiting coach instruction promises an attack this pass")
	check("下一轮" not in lesson.instruction(false,false) and "按 2" in lesson.instruction(false,false),"A ready coach kept a stale wait message")
	check("点击「护胸」" in lesson.instruction(true,false),"Mouse-only block instruction lost its real input")

	var old=state.default_profile()
	old.settings.guided_practice_v087=true
	old.settings.erase("guided_combat_v122")
	old.coins=1234; old.renown=22; old.wins=9; old.matches=15
	old.campaign_cleared=[1,2,3]
	for item in state.items:
		if item.id not in old.owned and old.equipped.has(str(item.slot)):
			old.owned.append(item.id); old.equipped[str(item.slot)]=item.id
			break
	var clean=state.sanitize(old)
	check(clean.owned==old.owned and clean.equipped==old.equipped and clean.coins==old.coins and clean.campaign_cleared==old.campaign_cleared,"Course migration changed legacy property or progress")
	check(clean.settings.guided_practice_v087 and not clean.settings.guided_combat_v122,"Legacy input course was inferred to prove the new supported-block lesson")
	var invalid=old.duplicate(true); invalid.settings.guided_combat_v122="true"
	check(not state.sanitize(invalid).settings.guided_combat_v122,"Non-boolean course marker bypassed sanitization")

	var previous_profile: Dictionary=state.profile
	var previous_save: String=state.save_path
	var previous_backup: String=state.backup_path
	state.save_path=qa_save; state.backup_path=qa_backup; state.profile=clean
	var main=load("res://scripts/main.gd").new()
	check(main._needs_combat_refresher122(),"Old-course graduate was not offered a refresher")
	var recommended: Guide=main._new_practice_guide122()
	check(recommended.step==5 and recommended.first_step==5,"Refresher did not start at contact training")
	check(main._new_practice_guide122(true).step==0,"Legacy player cannot explicitly repeat the full course")
	for stage in range(5,8):
		var caption_lesson=Guide.new();caption_lesson.first_step=5;caption_lesson.step=stage
		check(caption_lesson.instruction().begins_with("专项 %d/3" % (stage-4)),"Refresher caption does not identify its actual three-step sequence")
	var full_caption=main._new_practice_guide122(true)
	check(full_caption.instruction().begins_with("练习 1/8"),"Full-course option inherited partial numbering")
	# Do not award a completion flag for a step number with no actual evidence.
	main.active_guide=Guide.new(); main.active_guide.step=8
	main._on_lesson_completed()
	check(not state.profile.settings.guided_combat_v122,"A forged completed index bypassed contact/support evidence")

	var battle=load("res://scripts/battle.gd").new()
	battle.match_model=Model.new("arena",stats,stats,12202)
	battle.practice_guide=lesson
	battle.match_model.fighters[1].acted=true
	check(battle._practice_coach_waits122(),"Battle did not identify a coach suppressed before lesson seven completed")
	check(battle.match_model.fighters[1].acted,"Displaying the waiting hint reset the real attack gate")
	battle.exchange_log.append({"type":"hit","attacker":1,"pass":battle.match_model.pass_number-1})
	check(battle._practice_coach_waits122(),"An old pass contact hid the coach wait message")
	battle.exchange_log.append({"type":"hit","attacker":1,"pass":battle.match_model.pass_number})
	check(not battle._practice_coach_waits122(),"An actual block was relabeled as a suppressed coach attack")
	battle.exchange_log.clear()
	battle.match_model._reset_positions()
	check(not battle._practice_coach_waits122(),"Natural reracking did not clear the coaching wait indication")
	var terminal_fighter: Dictionary=battle.match_model.fighters[0]
	terminal_fighter.lean=.55; terminal_fighter.seat_support=1.0
	main.battle=battle; main.practice_match=true
	main.active_guide=support_lesson(terminal_fighter,5)
	main.active_guide.observe(terminal_fighter,"ended",.01,{},[BLOCK.duplicate(true)])
	check(not main.active_guide.complete(),"Final-pass hit skipped terminal physics confirmation")
	main._on_match_finished({"winner":1})
	check(main.active_guide.combat_verified() and state.profile.settings.guided_combat_v122,"Resolved terminal lesson did not save revised completion")
	check(state.profile.settings.guided_practice_v087 and state.profile.coins==1234 and state.profile.matches==15,"Refresher erased old completion or awarded competitive progress")
	var saved=state._read_save(qa_save)
	check(not saved.is_empty() and saved.settings.guided_combat_v122 and saved.owned==old.owned,"Revised lesson or old inventory did not survive save/load")
	check(not main._needs_combat_refresher122(),"Completed refresher was still required")
	state.profile=state.default_profile()
	main.active_guide=support_lesson(fighter_fixture(),5)
	var partial_fighter=fighter_fixture()
	main.active_guide.observe(partial_fighter,"charge",.01,{},[BLOCK.duplicate(true)])
	main.active_guide.observe(partial_fighter,"turn",.01,{},[])
	main._on_lesson_completed()
	check(state.profile.settings.guided_combat_v122 and not state.profile.settings.guided_practice_v087,"Partial attack/block lesson falsely completed input teaching")
	state.profile=state.default_profile()
	main.active_guide=support_lesson(partial_fighter)
	main.active_guide.observe(partial_fighter,"charge",.01,{},[BLOCK.duplicate(true)])
	main.active_guide.observe(partial_fighter,"turn",.01,{},[])
	main._on_lesson_completed()
	check(state.profile.settings.guided_practice_v087 and state.profile.settings.guided_combat_v122 and state.profile.settings.combat_brief_v044,"Full revised course did not persist all earned completion markers")
	state.profile=previous_profile; state.save_path=previous_save; state.backup_path=previous_backup
	main.battle=null; battle.free(); main.free()
	var result={"passed":failures.is_empty(),"checks":checks,"failures":failures,"qa_save":qa_save,"scope":"Tutorial event fixtures and isolated save/Main result integration; no runtime visual, OS input or human-comprehension claim. Real pause/restart coverage remains test_guide087 --resume-test."}
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("LEARNING122 ",failures)
	quit(0 if failures.is_empty() else 1)
