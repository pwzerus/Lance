extends SceneTree
## Protected small/headless regression of production height-to-angle callers.
## Broken flags are synthetic fixtures. No natural fracture, video, human input,
## body-feel or full-render verification is claimed by these paired checks.
const Model122 = preload("res://scripts/core/joust_match.gd")
const AI122 = preload("res://scripts/core/opponent_ai.gd")
const Catalogue122 = preload("res://scripts/core/catalogue.gd")
const Rider122 = preload("res://scripts/visual/rider_view.gd")

class RecordingModel122 extends "res://scripts/core/joust_match.gd":
	var requests: Array = [{},{}]
	func set_controls(index: int, aim: float, lean: float, boost: bool, delta: float, guard: float = -1.0) -> void:
		requests[index]={"aim":aim,"lean":lean,"boost":boost,"delta":delta,"guard":guard,"hand":hand_position(fighters[index])}
		super.set_controls(index,aim,lean,boost,delta,guard)

var failures: Array = []
var rows: Array = []
var checks = 0
var stats: Dictionary = {}
var probe_script
var report122 = ""
var fatal122 = false
var completed_entries122 = 0
const EXPECTED_ROWS122 = 72
const EXPECTED_ENTRIES122 = 24

func _initialize() -> void:call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok and message not in failures:failures.append(message)
func v122(value: Vector2) -> Array:return [value.x,value.y]

func run() -> void:
	var path=""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):path=argument.trim_prefix("--report=")
	var state=root.get_node_or_null("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():
		quit(2);return
	report122=path
	# A SceneTree --script is parsed before autoload registration. The actual
	# Battle refers to GameState; load its separate probe only after startup.
	probe_script=load("res://tests/test_experience122_battle_probe.gd")
	if probe_script==null or not probe_script.can_instantiate():
		fatal122=true;check(false,"Battle probe failed to initialize after GameState registration")
		finish122();return
	stats=Catalogue122.stats(state.items,state.default_profile().equipped)
	for side in range(2):
		for cached in [false,true]:
			for reach in [180.0,247.0,318.0]:
				if not entry122(geometry122.bind(side,cached,reach),5):finish122();return
		for offset in [-95.0,60.0]:
			if not entry122(pointer122.bind(side,offset),1):finish122();return
			if not entry122(physics122.bind(side,offset,false),1):finish122();return
		if not entry122(physics122.bind(side,0.0,true),1):finish122();return
		if not entry122(ai122.bind(side),1):finish122();return
	finish122()

func entry122(action: Callable, expected_rows: int) -> bool:
	var before=rows.size()
	var before_checks=checks
	action.call()
	if fatal122 or rows.size()!=before+expected_rows or checks<=before_checks:
		fatal122=true
		check(false,"Regression entry returned without all required rows/checks: "+str(action.get_method()))
		return false
	completed_entries122+=1
	return true

func finish122() -> void:
	check(rows.size()==EXPECTED_ROWS122,"Required regression rows were not all completed")
	check(completed_entries122==EXPECTED_ENTRIES122,"Required regression entry points were not all completed")
	var expected={"geometry":60,"Battle._set_pointer_aim":4,"Battle physics pointer height":4,"Battle physics autoplay":2,"OpponentAI.update":2}
	var actual={}
	for row in rows:
		var category=str(row.get("case",""))
		actual[category]=int(actual.get(category,0))+1
		if row.has("pairs"):check(row.pairs.size()==2,"Paired regression omitted intact or broken entry")
	for category in expected:check(int(actual.get(category,0))==int(expected[category]),"Missing required category: "+category)
	var passed=not fatal122 and failures.is_empty()
	var output=FileAccess.open(report122,FileAccess.WRITE)
	if output==null:push_error("Could not write broken-aim regression report");quit(2);return
	output.store_string(JSON.stringify({"passed":passed,"aborted":fatal122,"failures":failures,"checks":checks,"rows":rows,
		"expected_rows":EXPECTED_ROWS122,"completed_rows":rows.size(),"expected_entries":EXPECTED_ENTRIES122,"completed_entries":completed_entries122,"categories":actual,
		"scope":"Synthetic intact/broken pairs in the Godot engine. Production helper, model/draw tip projection, Battle._set_pointer_aim, Battle._physics_measured106 pointer and autoplay paths, Battle._update_ai and OpponentAI.update are executed. The recording model delegates to real set_controls and step; only Battle art/HUD/audio setup and view/event presentation are omitted. No string-source assertions, natural fracture statistics, real input, normal-speed motion or GPU-render claims.",
		"follow_up":"Use test_experience122_contact_play on an isolated GPU desktop for natural Main/Battle encounters and body poses. These still-frame sequences do not replace normal-speed motion review."},"\t"))
	output.close()
	print("BROKEN_AIM122 failures=",failures)
	quit(2 if fatal122 else 0 if passed else 1)

func geometry122(side: int, cached: bool, reach: float) -> void:
	var equipment=stats.duplicate(true);equipment.reach=reach
	var model=Model122.new("arena",equipment,equipment,12241)
	var fighter:Dictionary=model.fighters[side]
	fighter.aim=.12
	if cached:model._ensure_body115(side)
	for offset in [-250.0,-95.0,0.0,60.0,250.0]:
		fighter.broken=false
		var hand=Model122.hand_position(fighter)
		var height=hand.y+offset
		var command=Model122.aim_for_height122(fighter,height)
		var full_tip=Model122.tip_position(fighter)
		var full_length=Model122.lance_render_length(fighter)
		check(is_equal_approx(Model122.lance_length(fighter),reach),"Intact physical length no longer uses equipped reach")
		fighter.broken=true
		var stub_command=Model122.aim_for_height122(fighter,height)
		var stub_tip=Model122.tip_position(fighter)
		var stub_length=Model122.lance_render_length(fighter)
		var pose=Rider122.arm_pose(fighter)
		var angle=Model122.lance_render_angle(fighter)
		var drawn=Vector2(pose.right.hand)+Vector2(cos(angle)*int(fighter.direction),sin(angle))*stub_length
		check(Model122.hand_position(fighter).distance_to(hand)<.0001,"Synthetic fracture moved the held hand before any physics step")
		check(absf(command-stub_command)<.000001,"Same hand and height changed commanded angle at fracture")
		# Since 123 the cursor aims across two lanes. Compute the projected
		# height independently at full reach, even after the shaft breaks.
		var lane_rise=-2.0*float(fighter.lane_y)
		var low=maxf(-reach,reach*sin(-.68)+lane_rise)
		var high=minf(reach,reach*sin(.58)+lane_rise)
		var expected=clampf(offset,low,high)
		check(absf(reach*sin(command)-expected)<.02,"Height command differs from projected lane target")
		check(absf(reach*sin(stub_command)-expected)<.02,"Broken command differs from projected lane target")
		check(is_equal_approx(Model122.lance_length(fighter),66.0),"Stable input mapping incorrectly retained the intact collision length")
		check(stub_tip.distance_to(hand+(full_tip-hand)*(66.0/reach))<.001,"Broken collision tip is not the shortened collinear shaft")
		check(absf(stub_length-full_length*66.0/reach)<.001,"Broken rendered reach no longer matches the shortened shaft")
		check(drawn.distance_to(stub_tip)<.001,"Broken draw geometry and collision tip disagree")
		rows.append({"case":"geometry","side":side,"physical_pose":cached,"reach":reach,"height_offset":offset,
			"intact_command":command,"broken_command":stub_command,"hand":v122(hand),"full_tip":v122(full_tip),"stub_tip":v122(stub_tip),"draw_tip_error":drawn.distance_to(stub_tip)})

func battle122(side: int, broken: bool):
	var battle=probe_script.new()
	if not is_instance_valid(battle):
		fatal122=true;check(false,"Deferred Battle probe could not be instantiated")
		return null
	battle.match_model=RecordingModel122.new("arena",stats,stats,12251)
	# Mirror the player fixture, not control ownership. Opposing actual input
	# and AI methods retain indices 0/1 in both facing configurations.
	if side==1:
		for index in range(2):
			battle.match_model.fighters[index].direction=-int(battle.match_model.fighters[index].direction)
			battle.match_model.fighters[index].lane_y=-float(battle.match_model.fighters[index].lane_y)
	battle.match_model.fighters[0].broken=broken
	battle.match_model.fighters[1].broken=broken
	battle.ai_rng.seed=12252
	battle.ai_controller.configure({"skill":1.0,"awareness":1.0})
	battle.presentation_ready=true
	root.add_child(battle)
	if not battle.probe_ready122:
		fatal122=true;check(false,"Battle probe did not complete its ready callback")
		battle.free();return null
	battle.world=Node2D.new()
	battle.world.position=Vector2(720,500)
	battle.add_child(battle.world)
	return battle

func pointer122(side: int, offset: float) -> void:
	var battle=battle122(side,false)
	if battle==null:return
	var fighter:Dictionary=battle.match_model.fighters[0]
	var hand=Model122.hand_position(fighter)
	var height=hand.y+offset
	var screen=battle.get_canvas_transform()*(Vector2(900,height)+battle.world.position)
	battle._set_pointer_aim(screen)
	var intact=float(battle.pointer_aim)
	var revision=int(battle.aim_revision)
	fighter.broken=true
	battle._set_pointer_aim(screen)
	check(absf(float(battle.pointer_aim)-intact)<.000001,"Battle pointer conversion jumped after a synthetic break")
	check(absf(float(battle.pointer_height120)-height)<.0001 and battle.pointer_height_valid120,"Battle did not retain the intended world height")
	check(int(battle.aim_revision)==revision,"Stationary cursor falsely registered an aiming revision on fracture")
	rows.append({"case":"Battle._set_pointer_aim","side":side,"height_offset":offset,"intact_command":intact,"broken_command":battle.pointer_aim,"aim_revision_before":revision,"aim_revision_after":battle.aim_revision})
	battle.free()

func physics122(side: int, offset: float, auto: bool) -> void:
	var results: Array=[]
	for broken in [false,true]:
		var battle=battle122(side,broken)
		if battle==null:return
		var model=battle.match_model
		var fighter:Dictionary=model.fighters[0]
		var before=float(fighter.aim)
		var height=Model122.head_position(model.fighters[1]).y if auto else Model122.hand_position(fighter).y+offset
		var expected=Model122.aim_for_height122(fighter,height)
		battle.autoplay=auto
		if not auto:
			battle._set_pointer_aim(battle.get_canvas_transform()*(Vector2(900,height)+battle.world.position))
			# A poisoned cached angle proves the actual physics callback derives
			# its request from the saved world height rather than this cache.
			battle.pointer_aim=-.51
		battle._physics_measured106(1.0/60.0)
		var request:Dictionary=model.requests[0]
		check(not request.is_empty(),"Production physics callback failed to issue player controls")
		check(not model.requests[1].is_empty(),"Production Battle AI caller failed to issue opponent controls")
		if not request.is_empty():
			check(absf(float(request.aim)-expected)<.000001,"Physics/autoplay input bypassed the stable equipment-length mapping")
			check(absf(float(fighter.aim)-before)<.10,"Physics callback snapped instead of easing the actual lance command")
			results.append({"broken":broken,"requested":request.aim,"expected":expected,"actual_after_step":fighter.aim,
				"hand_at_request":v122(Vector2(request.hand)),"view_update_calls":battle.view_updates,"physics_time":model.time_elapsed,"ai_requested":model.requests[1].aim})
		check(battle.view_updates==1 and model.time_elapsed>0.0,"Fixture did not traverse the real Battle physics update and model step")
		var paused_aim=float(fighter.aim)
		battle.paused=true
		model.requests=[{},{}]
		battle._physics_measured106(1.0/60.0)
		check(model.requests[0].is_empty() and fighter.aim==paused_aim,"Paused callback advanced fractured-lance aiming")
		battle.free()
	check(results.size()==2,"Physics fixture did not complete both fracture states")
	if results.size()==2:
		check(absf(float(results[0].requested)-float(results[1].requested))<.000001,"Paired complete physics calls demanded different player angles after fracture")
		check(absf(float(results[0].ai_requested)-float(results[1].ai_requested))<.000001,"Battle._update_ai demanded a different angle after fracture")
	rows.append({"case":"Battle physics autoplay" if auto else "Battle physics pointer height","side":side,"height_offset":offset,"pairs":results})

func ai122(side: int) -> void:
	var results: Array=[]
	for broken in [false,true]:
		var model=RecordingModel122.new("arena",stats,stats,12261)
		model.fighters[side].broken=broken
		var controller=AI122.new()
		controller.configure({"skill":1.4,"awareness":1.4})
		var random=RandomNumberGenerator.new();random.seed=12262
		var decision=controller.update(model,side,1,1.0/60.0,random,false)
		var aimed_y=lerpf(controller.target_y,controller.aim_point,smoothstep(AI122.STEADY_RANGE.x,AI122.STEADY_RANGE.y,1.4))
		var request:Dictionary=model.requests[side]
		check(not request.is_empty(),"OpponentAI.update did not issue real model controls")
		if not request.is_empty():
			# set_controls already moved the live hand. Use the captured request
			# hand to compute the independent expected pre-control angle.
			var expected=asin(clampf((aimed_y-Vector2(request.hand).y)/float(stats.reach),-.629,.548))
			check(absf(float(request.aim)-expected)<.000001,"OpponentAI used broken physical length as its input sensitivity")
			results.append({"broken":broken,"requested":request.aim,"expected":expected,"target_y":decision.target_y,"aimed_y":aimed_y,"actual_after_controls":model.fighters[side].aim})
	check(results.size()==2,"AI fixture did not complete both fracture states")
	if results.size()==2:check(absf(float(results[0].requested)-float(results[1].requested))<.000001,"Identical AI observation required a different angle after fracture")
	rows.append({"case":"OpponentAI.update","side":side,"pairs":results})
