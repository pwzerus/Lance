extends "test_ground117.gd"
## Compare old first-touch audio with normal-contact energy on identical
## controlled ground trajectories. No force, pose or health is prescribed
## by production feedback; horizontal/vertical velocities below are fixtures.
func run115() -> void:
	var reference_path="";var old_body_path="";var hz=120
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hz="):hz=int(arg.trim_prefix("--hz="))
		if arg.begins_with("--report="):report=arg.trim_prefix("--report=")
		if arg.begins_with("--input="):reference_path=arg.trim_prefix("--input=")
		if arg.begins_with("--reference="):old_body_path=arg.trim_prefix("--reference=")
	if hz not in [30,60,120] or report.is_empty() or reference_path.is_empty() or old_body_path.is_empty() or FileAccess.file_exists(report) or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	items=Catalogue.load_items()
	var old_script=load(reference_path);var old_body=load(old_body_path)
	var results=[]
	for facing in [1,-1]:
		var reference=settled117(facing)
		if reference==null:continue
		for fixture in [
			{"name":"rest","height":0.0,"vx":0.0,"vy":0.0},
			{"name":"slide","height":0.0,"vx":480.0,"vy":0.0},
			{"name":"drop","height":180.0,"vx":0.0,"vy":0.0},
			{"name":"moving_drop","height":180.0,"vx":480.0,"vy":0.0},
			{"name":"hard_drop","height":180.0,"vx":0.0,"vy":320.0}]:
			var stage=Node2D.new();root.add_child(stage)
			var actors=[];var legacy=[];var cues=[];var timing=[0,0];var error=0.0
			for candidate in [false,true]:
				var body=Clone117.clone_body115(reference.body,Body115 if candidate else old_body)
				body.translate(Vector2(-body.system_centre().x,-float(fixture.height)))
				body.v=Vector2(float(fixture.vx)*facing,float(fixture.vy));body.pelvis_v=body.v;body.vel.fill(body.v)
				body.omega=0.0;body.pelvis_omega=0.0;body.shield_omega115=0.0
				for foot in body.feet115.values():foot.omega=0.0
				var actor=Fallen117.new() if candidate else old_script.new();stage.add_child(actor)
				var frame=Model.Rig115.body_pose(body,reference.capture115)
				actor.setup(reference.fighter,{"zone":"head","impulse":55.0,"direction":-facing},null,
					{"body":body,"captured":reference.capture115,"snapshot":frame,"previous_snapshot":frame,"current_snapshot":frame})
				actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
				if candidate:
					actor.ground_struck117.connect(func(point,strength,speed):
						cues.append({"age":actor.age,"point":point,"strength":strength,"speed":speed,"contact":actor.ground_feedback_pending117.duplicate(true)}))
				else:
					actor.landed.connect(func(point,strength):legacy.append({"age":actor.age,"point":point,"strength":strength,"speed":actor.landing_speed}))
				actors.append(actor)
			for tick in range(6*hz):
				for index in ([0,1] if tick%2==0 else [1,0]):
					var at=Time.get_ticks_usec();actors[index].advance(1.0/hz);timing[index]+=Time.get_ticks_usec()-at
				var a=actors[0].body;var b=actors[1].body
				error=maxf(error,maxf(a.x.distance_to(b.x),a.pelvis_x.distance_to(b.pelvis_x)))
				error=maxf(error,maxf(a.v.distance_to(b.v),a.pelvis_v.distance_to(b.pelvis_v)))
				for index in range(Body115.COUNT):error=maxf(error,maxf(a.p[index].distance_to(b.p[index]),a.vel[index].distance_to(b.vel[index])))
				for key in ["theta","omega","pelvis_theta","pelvis_omega","shield_theta115","shield_omega115"]:error=maxf(error,absf(float(a.get(key))-float(b.get(key))))
				check(actors[0].settled==actors[1].settled,"Feedback preserves rest timing: "+str(fixture.name))
			check(error==0.0,"Feedback preserves exact physical state: "+str([facing,fixture.name,error]))
			check(cues.size()<=5,"Ground response remains bounded")
			check(actors[1].landing_count==1 and legacy.size()==1,"Legacy first-contact event stays exactly once")
			if fixture.name in ["rest","slide"]:check(cues.is_empty(),"Horizontal motion/rest is not a ground slam: "+str([facing,fixture.name,cues]))
			else:check(not cues.is_empty(),"Actual vertical landing has feedback: "+str([facing,fixture.name]))
			if fixture.name=="hard_drop":
				var strongest=0.0
				for cue in cues:strongest=maxf(strongest,float(cue.speed))
				check(strongest>600.0,"A light first touch must not suppress the subsequent heavy trunk landing")
			for cue in cues:check(is_finite(float(cue.speed)) and float(cue.strength)>=0.0 and float(cue.strength)<=1.0,"Finite bounded ground cue")
			results.append({"fixture":fixture,"facing":facing,"legacy_first_touch":legacy,"ground_cues":cues,"state_error":error,"old_cpu_us":timing[0],"new_cpu_us":timing[1]})
			stage.free()
		reference.get_parent().free()
	FileAccess.open(report,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"cases":results,"callback_hz":hz,"reference_actor_sha256":FileAccess.get_sha256(reference_path),"reference_solver_sha256":FileAccess.get_sha256(old_body_path),"scope":"Controlled same-body ground tests; paired preserved pre-feedback actor/solver, exact trajectory and rest equivalence. Audio cue data only, not listening or real controls."},"\t"))
	quit(0 if failures.is_empty() else 1)
