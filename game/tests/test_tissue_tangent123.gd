extends SceneTree
## Portable material contract: production by default; explicit hashed solver optional.
const Model123=preload("res://scripts/core/joust_match.gd")
const Catalogue123=preload("res://scripts/core/catalogue.gd")
const PRODUCTION_BODY123="res://scripts/visual/rider_body114.gd"
var new_script123:Script
var capture123:Dictionary={}
var failures123:Array=[]
var rows123:Array=[]
var checks123=0
var capped_count123=0
var uncapped_count123=0

func _initialize()->void:
	call_deferred("run")

func check123(value:bool,label:String)->void:
	checks123+=1
	if not value and label not in failures123:failures123.append(label)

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
		kit.armor=armor;var stats=Catalogue123.stats(catalogue,kit)
		for facing in [1,-1]:
			var model=Model123.new("war",stats,stats,123456)
			model.fighters[0].direction=facing;model.fighters[0].x=0.0;model.fighters[0].lean=.3;model.fighters[0].guard=.5
			model._ensure_body115(0);capture123=model.bodies115[0].captured.data.duplicate(true)
			for anterior in [false,true]:
				var limit=sqrt((1800000.0 if anterior else 2000000.0)/8000000.0)
				for strain in [-.01,0.10,limit-.02,limit+.02,.70]:
					for turn in [0.0,.9]:
						for h in [1.0/480.0,1.0/120.0]:
							for direction in [-1.0,1.0]:probe123(anterior,strain,turn,h,direction)
				derivative123(anterior,limit)
	check123(capped_count123>0 and uncapped_count123>0,"Saturated and unsaturated material branches are both exercised")
	var identity={"body":solver,"body_sha256":FileAccess.get_sha256(solver),"model_sha256":FileAccess.get_sha256("res://scripts/core/joust_match.gd"),"driver_sha256":FileAccess.get_sha256(get_script().resource_path)}
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures123.is_empty(),"failures":failures123,"checks":checks123,"capped_cases":capped_count123,"uncapped_cases":uncapped_count123,"rows":rows123,"identity":identity,"scope":"Production captures and body by default; no old body or log/manifest dependency. Actual elastic force one-sided slopes and actual reciprocal velocity response, energy/momentum, no positional damping, retained ordinary dissipation. Optional candidate requires explicit SHA. No natural-fall, GPU, performance or player-acceptance claim."},"\t"))
	print("TISSUE_TANGENT123 checks=",checks123," failures=",failures123.size())
	quit(0 if failures123.is_empty() else 1)

func material123(anterior:bool)->Array:
	return [-.70,1.0,2.15,1800000.0] if anterior else [1.0,-.70,1.30,2000000.0]

func body123(anterior:bool,strain:float,turn:float):
	var b=new_script123.new();b.build(capture123.duplicate(true));b.translate(-b.system_centre())
	b.x=b.x.rotated(turn);b.pelvis_x=b.pelvis_x.rotated(turn);b.theta+=turn;b.pelvis_theta+=turn
	for i in range(b.COUNT):b.p[i]=b.p[i].rotated(turn)
	var hip=-.45 if anterior else 1.30+strain+.70*.30
	var knee=2.15+strain+.70*hip if anterior else .30
	var upper:Vector2=b.hip_down_axis().rotated(-b.facing*hip)*float(b.bones[4][2])
	b.p[b.KNEE_N]=b.anchor("hip_n")+upper
	b.p[b.ANKLE_N]=b.p[b.KNEE_N]+upper.normalized().rotated(b.facing*knee)*float(b.bones[5][2])
	b.v=Vector2.ZERO;b.omega=0.0;b.pelvis_v=Vector2.ZERO;b.pelvis_omega=0.0;b.vel.fill(Vector2.ZERO)
	return b

func strain123(body,m:Array)->float:
	return float(m[0])*body.flex("near_hip")+float(m[1])*body.flex("near_knee")-float(m[2])

func gradient123(body,m:Array)->Dictionary:
	# Derivative of the actual combined two-joint strain, not copied solver weights.
	var q:Vector2=body.anchor("hip_n");var a:Vector2=body.p[body.KNEE_N]-q;var b:Vector2=body.p[body.ANKLE_N]-body.p[body.KNEE_N]
	var gp:Vector2=(float(m[0])+float(m[1]))*body.facing*Vector2(-a.y,a.x)/a.length_squared()
	var ga:Vector2=float(m[1])*body.facing*Vector2(-b.y,b.x)/b.length_squared();var gk=-gp-ga
	var gt:float=float(m[0])*body.facing+(q-body.pelvis_x).cross(gp)
	var w:float=gp.length_squared()/body.pelvis_mass+gt*gt/body.pelvis_inertia+gk.length_squared()*body.inv_mass[body.KNEE_N]+ga.length_squared()*body.inv_mass[body.ANKLE_N]
	return {"p":gp,"k":gk,"a":ga,"t":gt,"w":w}

func pose123(body)->PackedByteArray:
	var feet:Array=[]
	for key in body.feet115:feet.append([key,body.feet115[key].angle])
	return var_to_bytes([body.x,body.theta,body.pelvis_x,body.pelvis_theta,body.p,body.shield_theta115,feet])

func velocities123(body)->PackedByteArray:
	var feet:Array=[]
	for key in body.feet115:feet.append([key,body.feet115[key].omega])
	return var_to_bytes([body.v,body.omega,body.pelvis_v,body.pelvis_omega,body.vel,body.shield_omega115,feet])

func energy123(body)->float:
	var value:float=.5*body.mass*body.v.length_squared()+.5*body.inertia*body.omega*body.omega+.5*body.pelvis_mass*body.pelvis_v.length_squared()+.5*body.pelvis_inertia*body.pelvis_omega*body.pelvis_omega
	for i in range(body.COUNT):value+=.5*body.vel[i].length_squared()/body.inv_mass[i]
	value+=.5*body.shield_inertia115*body.shield_omega115*body.shield_omega115
	for foot in body.feet115.values():value+=.5*float(foot.inertia)*float(foot.omega)*float(foot.omega)
	return value

func force123(anterior:bool,wanted:float)->Dictionary:
	var body=body123(anterior,wanted,0.0);var m=material123(anterior);var actual=maxf(0.0,strain123(body,m));var g=gradient123(body,m)
	body.motor_step115=1.0/480.0;var h=body.motor_step115/5.0;var before:float=body.pelvis_theta
	body._leg_tissue117(body.posterior_pairs115[0],m[0],m[1],m[2],m[3],h)
	var impulse:float=(body.pelvis_theta-before)*body.pelvis_inertia/float(g.t)
	var force=-impulse/(body.motor_step115*h)
	return {"strain":actual,"force":force,"expected":minf(float(m[3]),8000000.0*actual*actual)}

func derivative123(anterior:bool,limit:float)->void:
	# Two resolved steps on each side; secants never cross the cap corner.
	var samples=[]
	for side in [-1.0,1.0]:
		for epsilon in [.002,.001]:
			var a=force123(anterior,limit+side*epsilon);var b=force123(anterior,limit+side*2.0*epsilon)
			var slope=(float(b.force)-float(a.force))/(float(b.strain)-float(a.strain))
			var expected=8000000.0*(float(a.strain)+float(b.strain)) if side<0.0 else 0.0
			check123(absf(slope-expected)<maxf(.05,absf(expected)*.00001),"Actual capped elastic force has correct one-sided slope")
			samples.append({"side":side,"step":epsilon,"slope":slope,"expected":expected})
	rows123.append({"kind":"one_sided_derivative","anterior":anterior,"mass":body123(anterior,.1,0.0).mass,"samples":samples})

func probe123(anterior:bool,wanted:float,turn:float,h:float,direction:float)->void:
	var body=body123(anterior,wanted,turn);var m=material123(anterior)
	var c=maxf(0.0,strain123(body,m));var saturated=8000000.0*c*c>=float(m[3]);var g=gradient123(body,m)
	body.motor_step115=h;body.pelvis_v=Vector2(7,-3)*direction;body.pelvis_omega=.4*direction
	body.vel[body.KNEE_N]=Vector2(-25,30)*direction;body.vel[body.ANKLE_N]=Vector2(40,-10)*direction
	var pose=pose123(body);var velocity=velocities123(body);var before:float=body.pelvis_omega
	var momentum:Vector2=body.linear_momentum();var angular:float=body.angular_momentum(Vector2.ZERO);var energy=energy123(body)
	var rate:float=Vector2(g.p).dot(body.pelvis_v)+float(g.t)*body.pelvis_omega+Vector2(g.k).dot(body.vel[body.KNEE_N])+Vector2(g.a).dot(body.vel[body.ANKLE_N])
	var stiffness=0.0 if saturated else 16000000.0*c
	var expected:float=-rate*(1.0-exp(-2.0*sqrt(stiffness*float(g.w))*h))/float(g.w)
	body._leg_tissue117(body.posterior_pairs115[0],m[0],m[1],m[2],m[3],h,true)
	var observed:float=(body.pelvis_omega-before)*body.pelvis_inertia/float(g.t)
	var scale=maxf(.001,absf(expected));var error=absf(observed-expected)/scale
	check123(error<.00001,"Actual damping matches the independently verified capped material tangent")
	check123(pose123(body)==pose,"Material damping leaves all positions unchanged")
	check123(body.linear_momentum().distance_to(momentum)<.003 and absf(body.angular_momentum(Vector2.ZERO)-angular)<.1,"Material damping preserves linear and angular momentum")
	check123(energy123(body)-energy<=maxf(.02,energy*.000001),"Material damping does not increase kinetic energy")
	if saturated:
		check123(velocities123(body)==velocity,"Flat scalar force branch adds no invented critical stiffness")
		capped_count123+=1
	else:
		if c<=0.0:check123(velocities123(body)==velocity,"Slack material adds no force or damping")
		uncapped_count123+=1
	# Verify the real elastic response separately, including capped and slack poses.
	var elastic=force123(anterior,wanted)
	check123(absf(float(elastic.force)-float(elastic.expected))<maxf(.0001,absf(float(elastic.expected))*.000001),"Actual elastic reaction matches the declared capped material")
	# Removing one invented critical term must not remove ordinary dissipation.
	var full=body123(anterior,wanted,turn);full.motor_step115=h;full.set_muscles(0.0,{});full.contacts.clear();full.pelvis_omega=.4
	var full_pose=pose123(full);var full_velocity=velocities123(full);var full_energy=energy123(full)
	var full_momentum:Vector2=full.linear_momentum();var full_angular:float=full.angular_momentum(Vector2.ZERO)
	full._damp_joints(h)
	check123(velocities123(full)!=full_velocity,"Full damping retains ordinary reciprocal joint dissipation")
	check123(pose123(full)==full_pose,"Full damping never changes pose")
	check123(energy123(full)-full_energy<=maxf(.02,full_energy*.000001),"Full damping remains dissipative")
	check123(full.linear_momentum().distance_to(full_momentum)<.003 and absf(full.angular_momentum(Vector2.ZERO)-full_angular)<.1,"Full damping retains internal momentum reciprocity")
	rows123.append({"kind":"response","anterior":anterior,"facing":body.facing,"mass":body.mass,"requested_strain":wanted,"strain":c,"turn":turn,"h":h,"direction":direction,"capped":saturated,"stiffness":stiffness,"rate":rate,"expected_impulse":expected,"observed_impulse":observed,"relative_error":error})
