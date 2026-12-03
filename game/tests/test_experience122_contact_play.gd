extends "test_feel120_play.gd"
## Natural Main/Battle exchanges, engine-injected input, rendered contact frames.
## The five stills are NOT normal-speed video or human/OS-input evidence.
const SAMPLE_TIMES122 = [0.0,.08,.20,.45,.80]
const Window122 = preload("res://scripts/core/window_activity.gd")
const Rider122 = preload("res://scripts/visual/rider_view.gd")
class Clock122 extends Node:
	var observe: Callable
	func _process(delta: float) -> void:
		if observe.is_valid(): observe.call(delta)
var observer122: Clock122
var enabled122 = false
var clock122 = 0.0
var cursor122 = 0
var tracks122: Array = []
var selected122: Dictionary = {}
var seen_hits122: Dictionary = {}
var previous122: Array = [{},{}]
var resets122: Array = []
var intact122 = 0
var broken122 = 0
var image_count122 = 0
var images122: Array = []
var inherited_images122: Array = []
var failure_keys122: Dictionary = {}
var max_tip_error122 = 0.0
var checked_frames122 = 0

func run() -> void:
	# Keep the inherited fresh-folder, QA-profile, protected-GPU requirements.
	# Eight games bound report/image volume; --first retains deterministic seeds.
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			var requested = int(argument.trim_prefix("--count="))
			if requested<1 or requested>8:
				push_error("Contact play122 requires --count between 1 and 8")
				quit(2);return
		if argument.begins_with("--solver="):
			push_error("Contact play122 uses the production solver only")
			quit(2);return
	await super.run()

func configure_game(index: int, battle) -> void:
	super.configure_game(index,battle)
	clock122=0.0;cursor122=0;tracks122=[];selected122={};seen_hits122={}
	previous122=[{},{}];resets122=[];intact122=0;broken122=0
	image_count122=0;images122=[];inherited_images122=[];failure_keys122={}
	max_tip_error122=0.0;checked_frames122=0;enabled122=true
	if is_instance_valid(observer122):observer122.queue_free()
	observer122=Clock122.new()
	observer122.observe=tick122
	root.add_child(observer122)
	if not RenderingServer.frame_post_draw.is_connected(observe_draw122):
		RenderingServer.frame_post_draw.connect(observe_draw122)

func tick122(delta: float) -> void:
	var battle=watched120.get_ref() if watched120 else null
	if not enabled122 or not is_instance_valid(battle) or not battle.presentation_ready:return
	if not battle.paused and not Window122.suspended():clock122+=maxf(0.0,delta)

func photo120(_battle,_key: String) -> void:
	# Replace the inherited approach/close/every-hit pictures with bounded,
	# timed sequences; inherited fall/rest/end and optional review stay intact.
	photo_busy120=false

func capture(name: String) -> void:
	await super.capture(name)
	inherited_images122.append(name+".png")

func fail122(key: String, message: String) -> void:
	if failure_keys122.has(key):return
	failure_keys122[key]=true
	failures.append("Contact play122 game %d: %s" % [index120,message])

func v122(value: Vector2) -> Array:
	return [value.x,value.y]

func event122(event: Dictionary) -> Dictionary:
	var out: Dictionary={}
	for key in ["type","pass","attacker","defender","zone","shield_region","glanced","broke","shield_broke","impulse","damage","support","attaint","ko","ko_reason","dead","attacker_speed","defender_speed"]:
		if event.has(key):out[key]=event[key]
	for key in ["position","contact_local","incoming"]:
		if event.has(key):out[key]=v122(Vector2(event[key]))
	return out

func observe_draw122() -> void:
	var battle=watched120.get_ref() if watched120 else null
	if not enabled122 or not is_instance_valid(battle) or not battle.presentation_ready or battle.paused or Window122.suspended():return
	var model=battle.match_model
	while cursor122<battle.exchange_log.size():
		var event:Dictionary=battle.exchange_log[cursor122]
		cursor122+=1
		if str(event.get("type",""))!="hit":continue
		var side=int(event.attacker)
		seen_hits122["%d/%d" % [int(event.get("pass",model.pass_number)),side]]=true
		var fighter:Dictionary=model.fighters[side]
		if bool(event.get("broke",false)) or bool(fighter.broken):
			broken122+=1
			continue
		intact122+=1
		if selected122.has(side):continue
		selected122[side]=true
		var rider=model.bodies115[side]
		tracks122.append({"attacker":side,"pass":int(event.get("pass",model.pass_number)),
			"first_render_game_time":clock122,"first_render_model_time":model.time_elapsed,
			"event":event122(event),"clearance_at_first_render":rider!=null and bool(rider.lance_clearance122),
			"next_sample":0,"samples":[]})
	check_clearance122(battle)
	var due: Array=[]
	for track in tracks122:
		var elapsed=clock122-float(track.first_render_game_time)
		while int(track.next_sample)<SAMPLE_TIMES122.size() and elapsed+.000001>=float(SAMPLE_TIMES122[int(track.next_sample)]):
			due.append({"track":track,"target":float(SAMPLE_TIMES122[int(track.next_sample)]),"elapsed":elapsed})
			track.next_sample=int(track.next_sample)+1
	if due.is_empty():return
	# One Image exists only during this call. Simultaneous samples share one
	# current framebuffer; no readback arrays or videos accumulate in memory.
	if image_count122>=10:
		fail122("image_budget","Timed contact image budget exceeded")
		return
	var filename="g%02d_contact122_%02d.png" % [index120,image_count122]
	var picture=root.get_texture().get_image()
	var saved=picture.save_png(folder+"/"+filename)
	picture=null
	if saved!=OK:fail122("image_save","Could not save a contact framebuffer")
	image_count122+=1;images122.append(filename)
	var pose=[side122(battle,0),side122(battle,1)]
	for request in due:
		request.track.samples.append({"image":filename,"requested_offset":request.target,
			"actual_offset":request.elapsed,"lateness":float(request.elapsed)-float(request.target),
			"game_time":clock122,"model_time":model.time_elapsed,"pass":model.pass_number,"phase":model.phase,
			"time_scale":Engine.time_scale,"sides":pose.duplicate(true),
			"feedback":[battle.contact_label.text,battle.enemy_contact_label.text],
			"feedback_visible":[battle.contact_label.is_visible_in_tree(),battle.enemy_contact_label.is_visible_in_tree()],
			"camera_zoom":v122(battle.camera.zoom),"camera_offset":v122(battle.camera.offset)})

func check_clearance122(battle) -> void:
	var model=battle.match_model
	for side in range(2):
		var rider=model.bodies115[side]
		var current={"id":rider.get_instance_id() if rider!=null else 0,
			"active":rider!=null and bool(rider.lance_clearance122),"pass":int(model.pass_number),
			"phase":str(model.phase),"projection":float(rider.clearance_projection_aim122) if rider!=null else 0.0}
		var old:Dictionary=previous122[side]
		current.activation_pass=int(old.get("activation_pass",current.pass)) if not old.is_empty() and int(old.id)==int(current.id) and bool(old.active) else int(current.pass)
		if not old.is_empty() and bool(old.active):
			if int(old.id)==int(current.id):
				if not bool(current.active):fail122("lost_%d" % side,"Clearance reset inside the same physical rider")
				if absf(float(old.projection)-float(current.projection))>.000001:fail122("ref_%d" % side,"Contact projection reference changed before rerack")
			else:
				if int(current.pass)<=int(old.activation_pass) or str(current.phase)=="turn":
					fail122("reset_%d" % side,"Clearance body reset before next-round rerack")
				resets122.append({"side":side,"before":old.duplicate(),"after":current.duplicate(),"game_time":clock122})
		if bool(current.active):
			# A turn announces the upcoming pass while the previous body is still
			# riding out. Require a contact on this body, not the UI pass counter.
			if (old.is_empty() or not bool(old.active) or int(old.id)!=int(current.id)) and not seen_hits122.has("%d/%d" % [int(current.pass),side]):
				fail122("early_%d" % side,"New body enabled clearance without a natural hit")
		previous122[side]=current
		var fighter:Dictionary=model.fighters[side]
		if bool(fighter.get("unseated",false)):continue
		var view=battle.riders[side]
		var arm=view.arm_pose(view.fighter)
		var angle=float(battle.Model.lance_render_angle(view.fighter))
		var length=float(battle.Model.lance_render_length(view.fighter))
		var drawn=Vector2(arm.right.hand)+Vector2(cos(angle)*int(view.fighter.direction),sin(angle))*length
		var error=drawn.distance_to(battle.Model.tip_position(fighter))
		max_tip_error122=maxf(max_tip_error122,error);checked_frames122+=1
		if error>.01:fail122("tip_%d" % side,"Mounted draw geometry differs from model tip by %.4f px" % error)

func side122(battle,side: int) -> Dictionary:
	var fighter:Dictionary=battle.match_model.fighters[side]
	var view=battle.riders[side]
	var actor=null
	for candidate in battle.effects.bodies:
		if is_instance_valid(candidate) and int(candidate.fighter.direction)==int(fighter.direction):
			actor=candidate;view=candidate.visual;break
	var posed:Dictionary=view.arm_pose(view.fighter) if actor==null else view.detached_pose
	var transform=Transform2D.IDENTITY if actor==null else Transform2D(actor.rotation,actor.position)
	var angle=float(battle.Model.lance_render_angle(view.fighter))
	var reach=float(battle.Model.lance_render_length(view.fighter))
	var hand=Vector2(posed.right.hand)
	var held_tip=transform*(hand+Vector2(cos(angle)*int(view.fighter.direction),sin(angle))*reach)
	var helmet_frame:Transform2D=view.head_transform(posed,view.fighter)
	var shield_frame:Transform2D=view.shield_pose_transform(posed,view.fighter)
	var head_fit:Dictionary=view.HeadFit.layout(view.fighter.stats)
	var row={"side":side,"direction":fighter.direction,"mode":"mounted" if actor==null else "detached",
		"hp":fighter.hp,"shield":fighter.shield,"broken":fighter.broken,"ko":fighter.ko,
		"unseated":fighter.get("unseated",false),"unconscious":fighter.get("unconscious",false),
		"speed":fighter.speed,"aim_command":fighter.aim,"shaft_angle":battle.Model.lance_angle(view.fighter),
		"render_angle":angle,"render_length":reach,"held_draw_tip":v122(held_tip),
		"model_tip":v122(battle.Model.tip_position(fighter)),"model_comparison_applicable":actor==null,
		"rider_visible":view.is_visible_in_tree() and (actor!=null or not bool(fighter.get("unseated",false))),"held_lance_visible":view.detached_lance_visible,
		"torso_origin":v122(transform*Vector2(posed.torso_transform.origin)),
		"torso_angle":float(posed.torso_transform.get_rotation())+(float(actor.rotation) if actor!=null else 0.0),
		"helmet_center":v122(transform*(helmet_frame*Rect2(head_fit.helmet).get_center())),
		"shield_center":v122(transform*shield_frame.origin),"shield_grip":v122(transform*(shield_frame*Vector2(-10,4))),
		"arms":{},"legs":{},"mark":{},"clearance":{}}
	for arm_side in ["left","right"]:
		row.arms[arm_side]={}
		for joint in ["shoulder","elbow","hand"]:row.arms[arm_side][joint]=v122(transform*Vector2(posed[arm_side][joint]))
	var legs:Dictionary=view.seated_leg_pose(view.fighter) if actor==null else view.detached_legs
	var leg_transform=Transform2D(0.0,Vector2(float(fighter.x),float(fighter.get("lane_y",0.0)))) if actor==null else transform
	# Seated and detached leg art both use facing-local x; arm points do not.
	for leg_side in ["near","far"]:
		row.legs[leg_side]={}
		for joint in ["hip","knee","ankle","foot"]:
			row.legs[leg_side][joint]=v122(leg_transform*(Vector2(legs[leg_side][joint])*Vector2(int(view.fighter.direction),1)))
	var trace:Dictionary=view.contact_trace122(posed)
	if not trace.is_empty():
		row.mark={"zone":trace.zone,"style":trace.style,"alpha":trace.alpha,
			"point":v122(transform*(Transform2D(trace.surface)*Vector2(trace.point))),"age":view.contact_mark.get("age",0.0)}
	var rider=battle.match_model.bodies115[side]
	if rider!=null:
		row.clearance={"active":rider.lance_clearance122,"target":rider.clearance_target122,
			"reference":rider.clearance_projection_aim122,"impact_age":rider.impact_age,
			"transferred":rider.transferred,"detached":rider.detached}
	if actor!=null:
		row.fall_age=actor.age;row.fall_settled=actor.settled
		if is_instance_valid(actor.loose_lance):
			row.mode="detached_released_lance"
			for child in actor.loose_lance.get_children():
				if child is Rider122 and child.lance_only:
					row.released_draw_tip=v122(battle.world.to_local(child.global_transform*Vector2(battle.Model.lance_render_length(child.fighter),0)))
	return row

func inspect_game(index: int, battle, row: Dictionary) -> void:
	enabled122=false
	super.inspect_game(index,battle,row)
	for track in tracks122:
		if int(track.next_sample)<SAMPLE_TIMES122.size():
			fail122("missing_%d" % int(track.attacker),"Natural intact contact sequence ended before all requested samples")
	row.contact122={"natural_intact_contacts":intact122,"natural_broken_contacts":broken122,
		"observed_intact_attackers":tracks122.size(),"sequences":tracks122.duplicate(true),
		"timed_images":images122.duplicate(),"other_images":inherited_images122.duplicate(),
		"clearance_resets":resets122.duplicate(true),"max_mounted_model_draw_tip_error":max_tip_error122,
		"mounted_tip_checks":checked_frames122,"missing_intact_side_is_coverage_gap":tracks122.size()<2,
		"clock":"Cumulative unpaused Node._process delta (game/time-scaled seconds), including terminal presentation; offset zero is the first rendered frame observing the natural event. Actual offsets and lateness are recorded, never relabelled as exact timing.",
		"limits":"At most the first intact-lance contact per attacking side per game, five requested times each; still frames, no video or human readability claim. No natural intact contact means missing coverage, not a fabricated hit. Model/draw tip comparison only applies while mounted; detached/released weapons are recorded from their own renderer, not the stale mounted fighter."}

func control_scope120() -> String:
	return super.control_scope120()+" Natural first intact-lance contact per side recorded at 0/.08/.20/.45/.80 game-second offsets, both rider poses and actual feedback. No forced damage, KO, fall, fracture, clearances or outcome. Bounded still captures are not normal-speed motion evidence or a performance benchmark."
