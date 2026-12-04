extends "res://tests/test_tissue_tangent123.gd"
## Portable passive-energy contract. Uses actual operators, no frozen logs/solver copies.
## A closed cycle checks whether the knee-dependent hip compression is conservative.
const HIP_GRID123=[0.0,PI/4.0,PI/2.0,2.0943951023931953]
const KNEE_GRID123=[.03,.50,PI/2.0,2.10,2.30,2.50]
const PARTS123=["hip","knee","posterior","anterior"]
const MOTOR_H123=1.0/120.0
const SWEEP_H123=MOTOR_H123/5.0
var armor_label123=""
var grid_count123=0
var damp_count123=0
var full_damp_count123=0
var loops123:Array=[]
var covariance123:Dictionary={}
var max_linear123=0.0
var max_angular123=0.0

func run()->void:
	var args:Dictionary={}
	for arg in OS.get_cmdline_user_args():
		if arg=="--test-profile":continue
		var key=arg.get_slice("=",0)
		if key not in ["--report","--solver","--body-sha"] or args.has(key):quit(2);return
		args[key]=arg.substr(key.length()+1)
	var output=str(args.get("--report",""));var solver=str(args.get("--solver",PRODUCTION_BODY123));var expected=str(args.get("--body-sha",""))
	var state=root.get_node_or_null("GameState")
	if output.is_empty() or FileAccess.file_exists(output) or state==null or not str(state.save_path).contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if solver!=PRODUCTION_BODY123 and (expected.length()!=64 or FileAccess.get_sha256(solver)!=expected):quit(2);return
	if not expected.is_empty() and FileAccess.get_sha256(solver)!=expected:quit(2);return
	new_script123=load(solver)
	if new_script123==null:quit(2);return
	var catalogue=Catalogue123.load_items()
	var kit={"armor":"it_armor_0","helmet":"de_helmet_1","lance":"de_lance_long_1","shield":"de_shield_0","horse":"horse_bay","caparison":"caparison_none","crest":"crest_bend"}
	for armor in ["it_armor_0","eng_armor_5"]:
		armor_label123=armor;kit.armor=armor;var stats=Catalogue123.stats(catalogue,kit)
		for facing in [1,-1]:
			var model=Model123.new("war",stats,stats,123456)
			model.fighters[0].direction=facing;model.fighters[0].x=0.0;model.fighters[0].lean=.3;model.fighters[0].guard=.5
			model._ensure_body115(0);capture123=model.bodies115[0].captured.data.duplicate(true)
			for turn in [0.0,.9]:
				for hip in HIP_GRID123:
					for knee in KNEE_GRID123:
						for part in PARTS123:grid_probe123(part,hip,knee,turn)
						if turn==0.0:
							for anterior in [false,true]:damping_grid123(anterior,hip,knee)
			for inside in [false,true]:cycle_probe123(inside)
	check123(grid_count123==768 and damp_count123==192 and full_damp_count123==96 and loops123.size()==8,"Fixed independent grid, both armor masses and facings are complete")
	var identity={"body":solver,"body_sha256":FileAccess.get_sha256(solver),"model_sha256":FileAccess.get_sha256("res://scripts/core/joust_match.gd"),"driver_sha256":FileAccess.get_sha256(get_script().resource_path),"shared_helpers_sha256":FileAccess.get_sha256("res://tests/test_tissue_tangent123.gd")}
	var report={"passed":failures123.is_empty(),"failures":failures123,"checks":checks123,"grid_cases":grid_count123,"damping_cases":damp_count123,"full_damping_cases":full_damp_count123,"maximum_linear_projection_residual":max_linear123,"maximum_first_order_angular_projection_residual":max_angular123,"loops":loops123,"rows":rows123,"identity":identity,"scope":"Portable actual Body passive operator contract, with current real light/heavy equipment captures. No engine step, collision, rest gating or historical snapshot dependency. Generalized torques are measured by mass-weighted displacement virtual work; float32 ULP bounds are reported. Independent capped potential gradients and resolved closed cycles test mono/biarticular consistency. No calibration to case49, natural-fall, rendering or human-acceptance claim."}
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("PASSIVE_MATERIAL123 checks=",checks123," failures=",failures123.size())
	quit(0 if failures123.is_empty() else 1)

func grid_body123(hip:float,knee:float,turn:float):
	var b=new_script123.new();b.build(capture123.duplicate(true));b.translate(-b.system_centre())
	b.x=b.x.rotated(turn);b.pelvis_x=b.pelvis_x.rotated(turn);b.theta+=turn;b.pelvis_theta+=turn
	for i in range(b.COUNT):b.p[i]=b.p[i].rotated(turn)
	var upper:Vector2=b.hip_down_axis().rotated(-b.facing*hip)*float(b.bones[4][2])
	b.p[b.KNEE_N]=b.anchor("hip_n")+upper
	b.p[b.ANKLE_N]=b.p[b.KNEE_N]+upper.normalized().rotated(b.facing*knee)*float(b.bones[5][2])
	b.v=Vector2.ZERO;b.omega=0.0;b.pelvis_v=Vector2.ZERO;b.pelvis_omega=0.0;b.vel.fill(Vector2.ZERO)
	b.shield_omega115=0.0
	for foot in b.feet115.values():foot.omega=0.0
	b.set_muscles(0.0,{})
	for joint in b.fast_joints115:joint.active_target115=false
	b.motor_step115=MOTOR_H123
	return b

func capped_potential123(strain:float,stiffness:float,cap:float)->float:
	var c=maxf(0.0,strain);var end=sqrt(cap/stiffness)
	return stiffness*c*c*c/3.0 if c<=end else stiffness*end*end*end/3.0+cap*(c-end)

func potential123(part:String,hip:float,knee:float,limits:Dictionary)->float:
	match part:
		"hip":return capped_potential123(hip-float(limits.hip_end)+.10*smoothstep(2.2,2.55,knee),float(limits.hip_k),float(limits.hip_cap))
		"knee":return capped_potential123(knee-float(limits.knee_end),float(limits.knee_k),float(limits.knee_cap))+capped_potential123(float(limits.knee_start)-knee,80000000.0,1200000.0)
		"posterior":return capped_potential123(hip-.70*knee-1.30,8000000.0,2000000.0)
		"anterior":return capped_potential123(-.70*hip+knee-2.15,8000000.0,1800000.0)
	return 0.0

func potential_force123(part:String,hip:float,knee:float,limits:Dictionary,epsilon:float)->Vector2:
	# Scalar potential is differentiated independently of the solver Jacobian.
	return Vector2(-(potential123(part,hip+epsilon,knee,limits)-potential123(part,hip-epsilon,knee,limits))/(2.0*epsilon),-(potential123(part,hip,knee+epsilon,limits)-potential123(part,hip,knee-epsilon,limits))/(2.0*epsilon))

func ulp123(value:float)->float:
	return pow(2.0,floor(log(maxf(absf(value),pow(2.0,-126.0)))/log(2.0))-23.0)

func dot_round_bound123(point:Vector2,tangent:Vector2)->float:
	return 2.0*(absf(tangent.x)*ulp123(point.x)+absf(tangent.y)*ulp123(point.y))

func measure123(part:String,hip:float,knee:float,turn:float)->Dictionary:
	var b=grid_body123(hip,knee,turn)
	var jh=b.fast_joints115[4];var jk=b.fast_joints115[5]
	var limits={"hip_end":jh.soft_end116,"hip_k":jh.stiffness116,"hip_cap":jh.torque116,"knee_end":jk.soft_end116,"knee_start":jk.soft_start116,"knee_k":jk.stiffness116,"knee_cap":jk.torque116}
	var actual_h:float=b.flex("near_hip");var actual_k:float=b.flex("near_knee")
	var u:Vector2=b.p[b.KNEE_N]-b.anchor("hip_n");var l:Vector2=b.p[b.ANKLE_N]-b.p[b.KNEE_N]
	# Actual force virtual work on independent coordinates at fixed pelvis/hip anchor.
	var knee_h=-float(b.facing)*Vector2(-u.y,u.x)
	var ankle_h=-float(b.facing)*Vector2(-(u+l).y,(u+l).x)
	var ankle_k=float(b.facing)*Vector2(-l.y,l.x)
	var x0:Vector2=b.x;var p0:Vector2=b.pelvis_x;var t0:float=b.theta;var pt0:float=b.pelvis_theta;var points:PackedVector2Array=b.p.duplicate()
	var before=pose123(b)
	match part:
		"hip":b._solve_joint(jh,SWEEP_H123)
		"knee":b._solve_joint(jk,SWEEP_H123)
		"posterior":b._leg_tissue117(b.posterior_pairs115[0],1.0,-.70,1.30,2000000.0,SWEEP_H123)
		"anterior":b._leg_tissue117(b.posterior_pairs115[0],-.70,1.0,2.15,1800000.0,SWEEP_H123)
	var dk:Vector2=(b.p[b.KNEE_N]-points[b.KNEE_N])/b.inv_mass[b.KNEE_N]
	var da:Vector2=(b.p[b.ANKLE_N]-points[b.ANKLE_N])/b.inv_mass[b.ANKLE_N]
	var time_scale=MOTOR_H123*SWEEP_H123
	var measured=Vector2(dk.dot(knee_h)+da.dot(ankle_h),da.dot(ankle_k))/time_scale
	var bound=Vector2(dot_round_bound123(b.p[b.KNEE_N],knee_h)/b.inv_mass[b.KNEE_N]+dot_round_bound123(b.p[b.ANKLE_N],ankle_h)/b.inv_mass[b.ANKLE_N],dot_round_bound123(b.p[b.ANKLE_N],ankle_k)/b.inv_mass[b.ANKLE_N])/time_scale
	var expected=potential_force123(part,actual_h,actual_k,limits,.00001)
	var expected2=potential_force123(part,actual_h,actual_k,limits,.00002)
	var impulse:Vector2=(b.x-x0)*b.mass+(b.pelvis_x-p0)*b.pelvis_mass
	var angular:float=x0.cross((b.x-x0)*b.mass)+p0.cross((b.pelvis_x-p0)*b.pelvis_mass)+b.inertia*(b.theta-t0)+b.pelvis_inertia*(b.pelvis_theta-pt0)
	for i in range(b.COUNT):
		var dp:Vector2=(b.p[i]-points[i])/b.inv_mass[i]
		impulse+=dp;angular+=points[i].cross(dp)
	return {"part":part,"armor":armor_label123,"facing":b.facing,"turn":turn,"hip":actual_h,"knee":actual_k,"measured":[measured.x,measured.y],"expected":[expected.x,expected.y],"gradient_convergence":expected.distance_to(expected2),"round_bound":[bound.x,bound.y],"linear_residual":impulse.length(),"angular_residual":absf(angular),"pose_unchanged":pose123(b)==before,"potential":potential123(part,actual_h,actual_k,limits),"hip_cap":jh.torque116,"knee_cap":jk.torque116,"leg_mass":1.0/b.inv_mass[b.KNEE_N]+1.0/b.inv_mass[b.ANKLE_N],"leg_length":u.length()+l.length()}

func grid_probe123(part:String,hip:float,knee:float,turn:float)->void:
	var row=measure123(part,hip,knee,turn);grid_count123+=1
	var q=Vector2(row.measured[0],row.measured[1]);var expected=Vector2(row.expected[0],row.expected[1]);var bound=Vector2(row.round_bound[0],row.round_bound[1])
	var tolerance=bound+Vector2.ONE*(.03+float(row.gradient_convergence)*2.0+expected.length()*.00002)
	check123(absf(q.x-expected.x)<=tolerance.x and absf(q.y-expected.y)<=tolerance.y,"Actual "+part+" force is the full gradient of its declared passive potential")
	check123(float(row.gradient_convergence)<maxf(.1,expected.length()*.00001),"Two independent energy-gradient steps converge")
	check123(float(row.linear_residual)<.005 and float(row.angular_residual)<.3,"Finite elastic projection has reciprocal linear and first-order angular reaction")
	max_linear123=maxf(max_linear123,float(row.linear_residual));max_angular123=maxf(max_angular123,float(row.angular_residual))
	if float(row.potential)==0.0:check123(bool(row.pose_unchanged),"Slack passive material changes no position")
	var cap=2000000.0 if part=="posterior" else 1800000.0 if part=="anterior" else float(row.hip_cap) if part=="hip" else maxf(1200000.0,float(row.knee_cap))
	check123(maxf(absf(q.x),absf(q.y))<=cap+maxf(tolerance.x,tolerance.y),"Passive generalized force preserves declared finite cap")
	var key="%s:%.6f:%.6f"%[part,hip,knee]
	if covariance123.has(key):
		var old:Dictionary=covariance123[key];var oldq=Vector2(old.measured[0],old.measured[1]);var oldbound=Vector2(old.round_bound[0],old.round_bound[1])
		var oldexpected=Vector2(old.expected[0],old.expected[1])
		check123(q.distance_to(oldq)<(tolerance+oldbound).length()+expected.distance_to(oldexpected)+.03,"Passive force is invariant across armor and covariant under mirror/whole-body rotation")
	else:covariance123[key]=row
	row["force_tolerance"]=[tolerance.x,tolerance.y]
	row["dimensionless_torque"]=[q.x/(float(row.leg_mass)*900.0*float(row.leg_length)),q.y/(float(row.leg_mass)*900.0*float(row.leg_length))]
	rows123.append(row)

func damping_grid123(anterior:bool,hip:float,knee:float)->void:
	var b=grid_body123(hip,knee,0.0);var m=material123(anterior)
	b.pelvis_v=Vector2(7,-3);b.pelvis_omega=.4;b.vel[b.KNEE_N]=Vector2(-25,30);b.vel[b.ANKLE_N]=Vector2(40,-10)
	var pose=pose123(b);var velocity=velocities123(b);var energy=energy123(b)
	var linear:Vector2=b.linear_momentum();var angular:float=b.angular_momentum(Vector2.ZERO)
	b._leg_tissue117(b.posterior_pairs115[0],m[0],m[1],m[2],m[3],MOTOR_H123,true)
	check123(pose123(b)==pose,"Actual biarticular damping leaves all poses unchanged")
	check123(energy123(b)-energy<=maxf(.02,energy*.000001),"Actual biarticular damping is dissipative")
	check123(b.linear_momentum().distance_to(linear)<.003 and absf(b.angular_momentum(Vector2.ZERO)-angular)<.1,"Actual biarticular damping is internally reciprocal")
	if strain123(b,m)<=0.0:check123(velocities123(b)==velocity,"Slack biarticular damping has no effect")
	damp_count123+=1
	if not anterior:
		var full=grid_body123(hip,knee,0.0)
		full.pelvis_v=Vector2(7,-3);full.pelvis_omega=.4;full.vel[full.KNEE_N]=Vector2(-25,30);full.vel[full.ANKLE_N]=Vector2(40,-10)
		var full_pose=pose123(full);var full_energy=energy123(full)
		var full_linear:Vector2=full.linear_momentum();var full_angular:float=full.angular_momentum(Vector2.ZERO)
		full._damp_joints(MOTOR_H123)
		check123(pose123(full)==full_pose,"Full actual passive damping changes no position or independent angle")
		check123(energy123(full)-full_energy<=maxf(.02,full_energy*.000001),"Full actual passive damping does not increase kinetic energy")
		check123(full.linear_momentum().distance_to(full_linear)<.003 and absf(full.angular_momentum(Vector2.ZERO)-full_angular)<.1,"Full actual passive damping keeps internal momentum reciprocal")
		full_damp_count123+=1

func integrate_cycle123(inside:bool,subdivisions:int)->Dictionary:
	var h0=1.90;var h1=2.05;var k0=2.25 if inside else .40;var k1=2.50 if inside else 1.20
	var vertices=[Vector2(h0,k0),Vector2(h1,k0),Vector2(h1,k1),Vector2(h0,k1)]
	var work=0.0;var bound=0.0;var absolute_work=0.0
	for edge in range(4):
		var start:Vector2=vertices[edge];var delta:Vector2=(vertices[(edge+1)%4]-start)/float(subdivisions)
		for i in range(subdivisions):
			var q=start+delta*(float(i)+.5);var row=measure123("hip",q.x,q.y,0.0)
			var force=Vector2(row.measured[0],row.measured[1]);var error=Vector2(row.round_bound[0],row.round_bound[1])
			var step_work=force.dot(delta);work+=step_work;absolute_work+=absf(step_work)
			bound+=absf(delta.x)*error.x+absf(delta.y)*error.y
	return {"subdivisions":subdivisions,"work":work,"absolute_work":absolute_work,"round_bound":bound}

func cycle_probe123(inside:bool)->void:
	var coarse=integrate_cycle123(inside,8);var fine=integrate_cycle123(inside,16)
	var extrapolated=(4.0*float(fine.work)-float(coarse.work))/3.0
	var bound=(4.0*float(fine.round_bound)+float(coarse.round_bound))/3.0
	# Resolved midpoint integration error, plus propagated position quantization.
	var tolerance=maxf(5.0,bound+absf(float(fine.work)-float(coarse.work))*.10)
	check123(absf(extrapolated)<=tolerance,"Passive hip compression performs zero work around a closed hip/knee cycle")
	loops123.append({"armor":armor_label123,"facing":int(capture123.facing),"inside_knee_transition":inside,"coarse":coarse,"fine":fine,"extrapolated_work":extrapolated,"tolerance":tolerance,"scope":"Only the real hip passive operator is called at fixed independent coordinates; no hard stop, active muscle, whole-step integration or other material is mixed in."})
