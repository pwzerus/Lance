extends "test_impact117.gd"
## Slide an actually settled shared rider with a known translational velocity.
## This isolates the ground solver from launch/support/health and compares
## contact friction with the extra rest damper. These are diagnostic fixtures,
## not production launch velocities or prescribed in-game final poses.
const Clone117=preload("res://tests/test_solver_pair115.gd")

func run115() -> void:
	var clone_helper=Clone117;var helper_path="res://tests/test_solver_pair115.gd"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report=arg.trim_prefix("--report=")
		if arg.begins_with("--reference="):helper_path=arg.trim_prefix("--reference=");clone_helper=load(helper_path)
	if report.is_empty() or FileAccess.file_exists(report) or not "--test-profile" in OS.get_cmdline_user_args() or OS.get_environment("GALUMU_MEMORY_BOUND")=="":quit(2);return
	items=Catalogue.load_items()
	var records=[]
	var probe_model=Model.new();probe_model._ensure_body115(0)
	var original=probe_model.bodies115[0].body
	var original_points=original.p.duplicate();var original_velocity=original.vel.duplicate()
	var probe=clone_helper.clone_body115(original,Body115)
	probe.translate(Vector2(123,17));probe.vel.fill(Vector2(29,31))
	var clone_error=0.0
	for i in range(Body115.COUNT):clone_error=maxf(clone_error,maxf(original.p[i].distance_to(original_points[i]),original.vel[i].distance_to(original_velocity[i])))
	check(clone_error==0.0,"Diagnostic clone changed its source: "+str(clone_error))
	if clone_error>0.0 or "--clone-only" in OS.get_cmdline_user_args():
		FileAccess.open(report,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"clone_error":clone_error,"helper_sha256":FileAccess.get_sha256(helper_path),"scope":"Diagnostic clone isolation only; no ground-motion conclusion."},"\t"))
		quit(0 if failures.is_empty() else 1);return
	for facing in [1,-1]:
		var actor=settled117(facing)
		if actor==null:continue
		for speed in [0.0,180.0,480.0,900.0]:
			for damper in [0.0,1.0]:
				var body=clone_helper.clone_body115(actor.body,Body115)
				body.translate(Vector2(-body.system_centre().x,0))
				body.conscious=false;body.set_muscles(0.0,{});body.rest=damper;body.rest_all=false
				body.v=Vector2(speed*facing,0);body.pelvis_v=body.v;body.vel.fill(body.v)
				body.omega=0;body.pelvis_omega=0;body.shield_omega115=0
				for foot in body.feet115.values():foot.omega=0
				var start:Vector2=body.system_centre();var stop=-1.0;var trace=[];var total_turn=0.0;var old_theta=float(body.theta)
				var initial_energy=mechanical117(body)
				for tick in range(4*120):
					body.step(1.0/120.0)
					var com:Vector2=body.system_centre()
					var velocity:Vector2=body.linear_momentum()/body.total_mass()
					total_turn+=absf(wrapf(float(body.theta)-old_theta,-PI,PI));old_theta=body.theta
					if stop<0 and absf(velocity.x)<3.0:stop=(tick+1)/120.0
					if tick%30==0:trace.append({"time":(tick+1)/120.0,"x":com.x,"y":com.y,"vx":velocity.x,"vy":velocity.y,"turn":body.theta,"energy":mechanical117(body),"contacts":body.contacts.keys()})
					check(com.is_finite() and velocity.is_finite(),"Finite ground state "+str([facing,speed,damper,tick]))
				var end:Vector2=body.system_centre()
				records.append({"facing":facing,"speed":speed,"extra_rest":damper,"travel":(end.x-start.x)*facing,"turn":total_turn,"stop":stop,
					"energy_before":initial_energy,"energy_after":mechanical117(body),"trace":trace})
				FileAccess.open(report+".partial",FileAccess.WRITE).store_string(JSON.stringify({"cases":records,"failures":failures},"\t"))
		actor.get_parent().free()
	FileAccess.open(report,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"cases":records,"helper_sha256":FileAccess.get_sha256(helper_path),
		"scope":"No rendering: controlled translation of an actual settled shared body, not a forced production trajectory. Measures contact friction and optional existing rest damping."},"\t"))
	print("GROUND117 cases=",records.size()," failures=",failures)
	quit(0 if failures.is_empty() else 1)

func mechanical117(body) -> float:
	return kinetic117(body)+body.total_mass()*Body115.GRAVITY*(body.ground-body.system_centre().y)

func settled117(facing:int):
	var m=prepare115(0,facing);m.mode="war"
	var physical=m.bodies115[1]
	var event=physical_contact115(m,"head",1.0)
	var stage=Node2D.new();root.add_child(stage)
	var actor=null
	for tick in range(960):
		if actor==null:
			advance115(m,1.0/120.0)
			if physical.detached:
				actor=Fallen117.new();stage.add_child(actor)
				actor.setup(m.fighters[1],event,null,m.take_body115(1))
				actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
		else:
			actor.advance(1.0/120.0)
			if actor.settled:return actor
	failures.append("Initial physical rest missing: "+str(facing));stage.free()
	return null
