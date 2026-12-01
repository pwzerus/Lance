extends "test_workers117.gd"
## Compare preserved c5, refactored serial and paired worker scheduling.
const Effects117=preload("res://scripts/visual/impact_fx.gd")
var shared117=false
var irregular117=false
const IRREGULAR117=[0.0,1.0/120.0,1.0/60.0,1.0/24.0,.094,.300]
const SAVED117=["cloth_g00_opponent.var","cloth_g21_player.var","cloth_g29_player.var","cloth_g29_opponent.var"]
func actor117(stage,script,zone:String,facing:int):
	if shared117:
		var index=["head","body","shield"].find(zone) if facing<0 else 3
		var saved:Dictionary=FileAccess.open("res://tests/fixtures/phys117/"+SAVED117[index],FileAccess.READ).get_var()
		var body=Body117.new()
		for key in saved.body:
			if key not in ["fast_joints115","fast_bones115","posterior_pairs115"]:body.set(key,saved.body[key])
		body.compile_joints115()
		var shared_actor=script.new();stage.add_child(shared_actor)
		shared_actor.setup(saved.fighter,{"zone":saved.zone,"direction":saved.direction,"impulse":saved.strength*110,"ko_reason":"impact"},null,
			{"body":body,"captured":saved.captured,"snapshot":saved.snapshot,"previous_snapshot":saved.snapshot,"current_snapshot":saved.snapshot})
		shared_actor.set_process(false);shared_actor.visual.set_process(false);shared_actor.far_leg.set_process(false)
		shared_actor.age=saved.age;shared_actor.ground_age=saved.ground_age;shared_actor.grounded=saved.body_grounded
		return shared_actor
	var model=Model.new();var fighter:Dictionary=model.fighters[0].duplicate(true)
	fighter.x=0.0;fighter.lane_y=0.0;fighter.direction=facing;fighter.speed=480.0
	fighter.lean=-.35;fighter.aim=.12;fighter.guard=.43;fighter.gait_moving=true;fighter.gait_phase=.60
	var source=Rider.new();source.fighter=fighter;source.mode="war"
	var actor=script.new();stage.add_child(actor)
	actor.setup(fighter,{"zone":zone,"impulse":105.0,"direction":-facing},source)
	actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
	source.free();return actor

func run() -> void:
	var reference_path=""
	for arg in OS.get_cmdline_user_args():
		if arg=="--shared":shared117=true
		if arg=="--irregular":irregular117=true
		if arg.begins_with("--report="):report_path=arg.trim_prefix("--report=")
		if arg.begins_with("--reference="):reference_path=arg.trim_prefix("--reference=")
	if report_path.is_empty() or reference_path.is_empty() or FileAccess.file_exists(report_path) or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	var reference=load(reference_path);var rows=[]
	for zone in ["head","body","shield"]:
		for hz in ([60] if irregular117 else [30,120] if shared117 else [30,60,120]):
			var stage=Node2D.new();root.add_child(stage)
			var groups=[];var events=[]
			for mode in range(3):
				var pair=[];var pair_events=[]
				for facing in [-1,1]:
					var actor=actor117(stage,reference if mode==0 else Fallen,zone,facing)
					var cues=[];pair_events.append(cues)
					actor.ground_struck117.connect(func(point,strength,speed):cues.append([actor.age,point,strength,speed]))
					pair.append(actor)
				groups.append(pair);events.append(pair_events)
			var times=[0,0,0];var errors=[0.0,0.0];var silhouette=0.0;var vector_exact=true;var pose_exact=true
			for tick in range(6*hz):
				var dt=float(IRREGULAR117[tick%IRREGULAR117.size()]) if irregular117 else 1.0/hz
				for mode in ([0,1,2] if tick%2==0 else [2,1,0]):
					var at=Time.get_ticks_usec()
					if mode==0:
						for actor in groups[mode]:actor.advance(dt)
					else:Effects117.advance_falls117(groups[mode],dt,mode==2)
					times[mode]+=Time.get_ticks_usec()-at
				for side in range(2):
					var old=groups[0][side]
					for mode in [1,2]:
						var actor=groups[mode][side]
						errors[mode-1]=maxf(errors[mode-1],compare117(old.body,actor.body))
						vector_exact=vector_exact and old.body.p==actor.body.p and old.body.vel==actor.body.vel and old.body.x==actor.body.x and old.body.v==actor.body.v and old.body.pelvis_x==actor.body.pelvis_x and old.body.pelvis_v==actor.body.pelvis_v
						pose_exact=pose_exact and old.settled==actor.settled and old.age==actor.age and old.landing_count==actor.landing_count
						silhouette=maxf(silhouette,points_error(global_points(old),global_points(actor)))
			check(errors[0]==0.0,"Serial refactor exact state",{"zone":zone,"hz":hz,"error":errors[0]})
			# Worker floating-point scalar roundoff in 356 was <=1.2e-16.
			# Keep all float32 positions/velocities and sleep time exactly equal;
			# this epsilon applies only to double angular scalars, not QA physics gates.
			check(vector_exact and pose_exact and errors[1]<=.000000000001,"Worker state and sleep continuity",{"zone":zone,"hz":hz,"error":errors[1],"vectors":vector_exact,"pose":pose_exact})
			check(silhouette<.00001,"Render silhouette preserved",{"error":silhouette})
			check(events[0]==events[1] and events[0]==events[2],"Contact cues and timing preserved",{"zone":zone,"hz":hz})
			for group in groups:
				for actor in group:check(actor.settled and actor.landing_count==(0 if shared117 else 1),"Final supported actor lifecycle")
			rows.append({"zone":zone,"hz":hz,"cpu_us":times,"serial_error":errors[0],"worker_error":errors[1],"vector_exact":vector_exact,"pose_time_exact":pose_exact,"silhouette_error":silhouette,"cues_equal":events[0]==events[2]})
			stage.free()
			FileAccess.open(report_path+".partial",FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures},"\t"))
	await lifecycle117()
	var fixture_hashes={}
	if shared117:
		for file in SAVED117:fixture_hashes[file]=FileAccess.get_sha256("res://tests/fixtures/phys117/"+file)
	FileAccess.open(report_path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"shared_body_captures":shared117,"fixture_hashes":fixture_hashes,"irregular_frame_schedule":IRREGULAR117 if irregular117 else [],"scope":"Preserved c5 vs serial split vs worker pair, 30/60/120Hz (shared resting captures 30/120, already grounded so no new first-landing event). Exact vectors/rest/cues and bounded double roundoff. No actual-game FPS or manual acceptance."},"\t"))
	quit(0 if failures.is_empty() else 1)

func lifecycle117() -> void:
	# Reopening/closing a battle may happen before release, in flight or on
	# the ground. No worker callable may retain a body beyond that teardown.
	for ticks in [0,1,20,60]:
		for cycle in range(3):
			var stage=Node2D.new();root.add_child(stage)
			var actors=[];var references=[]
			for facing in [-1,1]:
				var actor=actor117(stage,Fallen,"body",facing)
				actors.append(actor);references.append(weakref(actor.body))
			for tick in range(ticks):Effects117.advance_falls117(actors,1.0/60.0)
			if ticks>0:
				actors[0].free()
				Effects117.advance_falls117(actors,1.0/60.0)
			stage.free();actors.clear()
			await process_frame
			for reference in references:check(reference.get_ref()==null,"Finished worker releases its body on teardown",{"ticks":ticks,"cycle":cycle})
