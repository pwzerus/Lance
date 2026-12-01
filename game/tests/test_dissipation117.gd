extends "test_dissipation116.gd"
## Extra terminal-extension poses, with the same independent invariants.
func run() -> void:
	var path="";var solver=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg.begins_with("--solver="):solver=arg.trim_prefix("--solver=")
	if path.is_empty() or FileAccess.file_exists(path) or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	var rows=[]
	for facing in [-1,1]:
		for pose in range(6):
			for sample in range(8):
				var model=Model.new();model.fighters[0].direction=facing;model._ensure_body115(0)
				var body=model.bodies115[0].body
				if not solver.is_empty():body=load("res://tests/test_solver_pair115.gd").clone_body115(body,load(solver))
				if pose==0:body.theta-=.51*facing
				if pose==1:body.theta+=1.10*facing
				if pose>=2:
					var near_leg:bool=pose%2==0
					var knee:int=Body.KNEE_N if near_leg else Body.KNEE_F
					var ankle:int=Body.ANKLE_N if near_leg else Body.ANKLE_F
					var pivot:Vector2=body.anchor("hip_n" if near_leg else "hip_f")
					var thigh_length:float=body.p[knee].distance_to(pivot)
					var shin_length:float=body.p[ankle].distance_to(body.p[knee])
					var hip_flex:float=1.9 if pose<4 else -.3
					var knee_flex:float=.1 if pose<4 else 2.5
					var axis:Vector2=body.hip_down_axis().rotated(-hip_flex*facing)
					body.p[knee]=pivot+axis*thigh_length
					body.p[ankle]=body.p[knee]+axis.rotated(knee_flex*facing)*shin_length
				body.pelvis_contact115=sample%2==0
				if sample%3==0:body.contacts.left_hand=true
				if sample%3==1:body.contacts.shield=true
				var rng=RandomNumberGenerator.new();rng.seed=117940+sample
				body.v=Vector2(37,-21);body.pelvis_v=Vector2(-17,28);body.omega=1.6;body.pelvis_omega=-.8;body.shield_omega115=1.2
				for i in range(Body.COUNT):body.vel[i]=Vector2(rng.randf_range(-80,80),rng.randf_range(-80,80))
				for foot in body.feet115.values():foot.omega=-.7
				var linear=sum_momentum(body);var angular=body.angular_momentum(Vector2.ZERO);var energy=kinetic(body)
				var points=body.p.duplicate();var origin=body.x;var pelvis=body.pelvis_x
				body._damp_joints(1.0/120.0)
				var linear_error=(sum_momentum(body)-linear).length();var angular_error=absf(body.angular_momentum(Vector2.ZERO)-angular);var after=kinetic(body)
				if linear_error>.04 or angular_error>3.0 or after>energy+.1:failures.append("Dissipation invariant "+str([facing,pose,sample]))
				if points!=body.p or origin!=body.x or pelvis!=body.pelvis_x:failures.append("Damper changed pose")
				rows.append({"facing":facing,"pose":pose,"linear_error":linear_error,"angular_error":angular_error,"energy_before":energy,"energy_after":after})
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"cases":rows,"scope":"Terminal joint internal damping; unchanged positions and momentum, nonincreasing kinetic energy. Not full collision or visual acceptance."},"\t"))
	quit(0 if failures.is_empty() else 1)
