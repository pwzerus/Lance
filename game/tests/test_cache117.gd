extends "test_rules115.gd"
## A shield may break after its ground-contact cache was populated. Exercise
## the real break path and compare subsequent motion with an uncached solver.
func run115() -> void:
	var solver="";var reference=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report=arg.trim_prefix("--report=")
		if arg.begins_with("--solver="):solver=arg.trim_prefix("--solver=")
		if arg.begins_with("--reference="):reference=arg.trim_prefix("--reference=")
	if report.is_empty() or solver.is_empty() or reference.is_empty() or FileAccess.file_exists(report) or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	items=Catalogue.load_items()
	var rows=[]
	var helper=load("res://tests/test_solver_pair115.gd")
	for tier in [0,5]:
		for facing in [-1,1]:
			var model=prepare115(tier,facing)
			var physical=model.bodies115[1]
			var body=helper.clone_body115(physical.body,load(solver))
			var floor_y=float(body.ground)
			body.ground=body.p[Body115.HAND_L].y+8.0
			body._extension_contact("shield","shield")
			body.ground=floor_y
			check(body.extensions.shield.has("roll_x117"),"Diagnostic warmed shield cache")
			var before_count=body.extensions.shield.offsets.size()
			var old=helper.clone_body115(body,load(reference))
			for which in [old,body]:
				physical.body=which
				physical.shield_broken=false
				physical._break_shield115(model.fighters[1])
				which.set_muscles(0.0,{})
			check(not body.extensions.shield.has("roll_x117"),"Broken shield invalidates ground cache")
			if body.extensions.shield.has("roll_x117"):
				rows.append({"tier":tier,"facing":facing,"stale_cache":true,"before_vertices":before_count,"after_vertices":body.extensions.shield.offsets.size()})
				continue
			var error=0.0
			for tick in range(240):
				old.step(1.0/120.0);body.step(1.0/120.0)
				error=maxf(error,old.x.distance_to(body.x))
				error=maxf(error,absf(old.shield_theta115-body.shield_theta115))
				for index in range(Body115.COUNT):error=maxf(error,old.p[index].distance_to(body.p[index]))
			check(error==0.0,"Broken shield has identical uncached trajectory: "+str([tier,facing,error]))
			rows.append({"tier":tier,"facing":facing,"before_vertices":before_count,"after_vertices":body.extensions.shield.offsets.size(),"maximum_error":error})
	FileAccess.open(report,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"cases":rows,"scope":"Real shield-break mutation after warm contact cache; exact controlled trajectories, no visual or human approval."},"\t"))
	quit(0 if failures.is_empty() else 1)
