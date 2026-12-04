extends "res://tests/support/body_contract123.gd"
## Production contact regression adapted from test_experience123_tissue.gd and
## test_experience123_trunk.gd. Original probe functions and tolerances retained.
## Historical old-operator comparisons and saved-state replay are excluded.
var tissue_checks123=0
var failures:Array=[]
var tissue_rows123:Array=[]
var tissue_body_script123:Script=BodyContract123
var tissue_capture123:Dictionary={}
var tissue_max123={"gradient":0.0,"linear_position":0.0,"angular_position":0.0,"linear_velocity":0.0,"angular_velocity":0.0,"energy_gain":0.0}
var trunk_rows123:Array=[]
var trunk_max123={"gradient":0.0,"convergence":0.0,"position_linear":0.0,"position_angular":0.0,"velocity_linear":0.0,"velocity_angular":0.0,"energy_gain":0.0}

func _initialize()->void:call_deferred("run")
func check_tissue123(ok:bool,label:String)->void:
	tissue_checks123+=1
	if not ok and label not in failures:failures.append(label)

func run()->void:
	if not begin_contract123():quit(2);return
	var items=CatalogueContract123.load_items()
	var kit={"armor":"it_armor_0","helmet":"de_helmet_1","lance":"de_lance_long_1","shield":"de_shield_0","horse":"horse_bay","caparison":"caparison_none","crest":"crest_bend"}
	# Preserve the separate original thigh and trunk capture matrices.
	for armor in ["it_armor_0","eng_armor_5"]:
		kit.armor=armor;var stats=CatalogueContract123.stats(items,kit)
		for facing in [1,-1]:
			var model=ModelContract123.new("war",stats,stats,123455)
			var fighter:Dictionary=model.fighters[0]
			fighter.direction=facing;fighter.x=0.0;fighter.lean=.4;fighter.guard=.5;fighter.aim=-.08
			model._ensure_body115(0)
			check_tissue123(model.bodies115[0].body.get_script()==BodyContract123,"Thigh capture uses actual production Body")
			tissue_capture123=model.bodies115[0].captured.data.duplicate(true)
			for turn in [0.0,.7,-.9,2.4]:
				var body=make_tissue123(turn)
				check_tissue123(body._chest_sample123(body.x).distance<0.0,"Chest hull normals point outward")
				for edge in range(body.thigh_hull123.size()):
					for fraction in [0.0,.5,1.0]:gradient_probe123(turn,edge,fraction)
					response_probe123(turn,edge,-1.0)
					response_probe123(turn,edge,1.0)
				corner_probe123(body)
				separation_probe123(body)
	for armor in ["it_armor_0","eng_armor_5"]:
		kit.armor=armor;var stats=CatalogueContract123.stats(items,kit)
		for facing in [1,-1]:
			for lean in [-1.0,-.5,0.0,.5,1.0]:
				var model=ModelContract123.new("war",stats,stats,123455)
				var fighter:Dictionary=model.fighters[0]
				fighter.direction=facing;fighter.x=0.0;fighter.lean=lean;fighter.guard=.5;fighter.aim=-.08
				model._ensure_body115(0)
				check_tissue123(model.bodies115[0].body.get_script()==BodyContract123,"Trunk capture uses actual production Body")
				tissue_capture123=model.bodies115[0].captured.data.duplicate(true)
				for turn in [0.0,.7,-.9,2.4]:
					var body=make_tissue123(turn)
					check_tissue123(body._trunk_geometry123().is_empty(),"Captured legal riding posture has no hard-trunk overlap")
					var bx:Vector2=body.x;var bp:Vector2=body.pelvis_x
					body._trunk_contact123(body.motor_step115/5.0)
					check_tissue123(body.x==bx and body.pelvis_x==bp and body.trunk_impulse123==0.0,"Separated hard blocks receive no force")
					for flexion in [-.5,0.0,.5,1.15]:closed_waist_probe123(turn,flexion)
					if lean==.5:
						for edge in range(body.thigh_hull123.size()):
							trunk_gradient123(turn,edge)
							trunk_response123(turn,edge,-1.0)
							trunk_response123(turn,edge,1.0)
	check_tissue123(tissue_rows123.size()==320,"All 192 thigh gradient and 128 response fixtures executed")
	check_tissue123(trunk_rows123.size()==512,"All 320 closed-waist, 64 trunk gradient and 128 response fixtures executed")
	check_tissue123(sources_unchanged_contract123(),"Production sources unchanged during regression")
	var report={"passed":failures.is_empty(),"failures":failures,"checks":tissue_checks123,"thigh_rows":tissue_rows123,"thigh_maxima":tissue_max123,"trunk_rows":trunk_rows123,"trunk_maxima":trunk_max123,"sources":sources_contract123,"scope":"Current production capture and local geometry/material response only; no whole-body integration, GPU or player acceptance. Historical old-operator comparisons and saved-state replay excluded."}
	if not finish_contract123(report):quit(2);return
	print("SELF_CONTACT123 checks=",tissue_checks123," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)


func make_tissue123(turn:float):
	var body=tissue_body_script123.new();body.build(tissue_capture123.duplicate(true))
	body.translate(-body.system_centre())
	body.x=body.x.rotated(turn);body.pelvis_x=body.pelvis_x.rotated(turn)
	body.theta=turn;body.pelvis_theta=turn
	for i in range(body.p.size()):body.p[i]=body.p[i].rotated(turn)
	body.v=Vector2.ZERO;body.pelvis_v=Vector2.ZERO;body.omega=0.0;body.pelvis_omega=0.0
	body.vel.fill(Vector2.ZERO)
	body.motor_step115=1.0/480.0
	return body

func pose_contact123(body,edge:int)->Dictionary:
	var a:Vector2=body.thigh_hull123[edge];var b:Vector2=body.thigh_hull123[(edge+1)%body.thigh_hull123.size()]
	var n:Vector2=body.thigh_normals123[edge].rotated(body.theta)
	var tangent:Vector2=(b-a).normalized().rotated(body.theta)
	var q:Vector2=body.x+((a+b)*.5).rotated(body.theta)+n*6.0
	var hip=q-tangent*12.0
	body.pelvis_x=hip-Vector2(body.pelvis_anchors.hip_n).rotated(body.pelvis_theta)
	body.p[body.KNEE_N]=q+tangent*12.0
	return {"normal":n,"point":q,"hip":hip,"fraction":.5,"depth":2.0}

func contact_at123(body,fraction:float)->Dictionary:
	var hip:Vector2=body.anchor("hip_n");var q=hip.lerp(body.p[body.KNEE_N],fraction)
	var sample:Dictionary=body._chest_sample123(q)
	return {"point":q,"surface":sample.surface,"normal":sample.normal,"fraction":fraction,"depth":float(body.radius[body.KNEE_N])-float(sample.distance),"hip":hip}

func coordinate123(body,index:int)->float:
	match index:
		0:return body.x.x
		1:return body.x.y
		2:return body.theta
		3:return body.pelvis_x.x
		4:return body.pelvis_x.y
		5:return body.pelvis_theta
		6:return body.p[body.KNEE_N].x
	return body.p[body.KNEE_N].y

func set_coordinate123(body,index:int,value:float)->void:
	match index:
		0:body.x.x=value
		1:body.x.y=value
		2:body.theta=value
		3:body.pelvis_x.x=value
		4:body.pelvis_x.y=value
		5:body.pelvis_theta=value
		6:body.p[body.KNEE_N]=Vector2(value,body.p[body.KNEE_N].y)
		7:body.p[body.KNEE_N]=Vector2(body.p[body.KNEE_N].x,value)

func gradient_probe123(turn:float,edge:int,fraction:float)->void:
	var body=make_tissue123(turn);pose_contact123(body,edge)
	var contact=contact_at123(body,fraction);var j:Dictionary=body._thigh_jacobian123(contact)
	var expected=[j.chest.x,j.chest.y,j.chest_turn,j.pelvis.x,j.pelvis.y,j.pelvis_turn,j.knee.x,j.knee.y]
	var error=0.0;var fine_error=0.0;var convergence=0.0;var derivatives:Array=[]
	for index in range(8):
		var old=coordinate123(body,index)
		# At 1e-4 rad a float32 point can move only a few ULPs. Keep that
		# diagnostic, then independently require both resolvable steps to
		# agree with the analytic J and with one another; do not widen the gate.
		var epsilons=[.001,.01,.02] if index not in [2,5] else [.0001,.002,.004]
		var samples:Array=[];var scale=maxf(1.0,absf(float(expected[index])))
		for epsilon in epsilons:
			set_coordinate123(body,index,old+float(epsilon));var actual_plus=coordinate123(body,index);var plus=-float(contact_at123(body,fraction).depth)
			set_coordinate123(body,index,old-float(epsilon));var actual_minus=coordinate123(body,index);var minus=-float(contact_at123(body,fraction).depth)
			set_coordinate123(body,index,old)
			samples.append((plus-minus)/(actual_plus-actual_minus))
		fine_error=maxf(fine_error,absf(float(samples[0])-float(expected[index]))/scale)
		for sample in [samples[1],samples[2]]:error=maxf(error,absf(float(sample)-float(expected[index]))/scale)
		convergence=maxf(convergence,absf(float(samples[1])-float(samples[2]))/scale)
		derivatives.append({"coordinate":index,"analytic":expected[index],"steps":epsilons,"numeric":samples})
	var linear:Vector2=j.chest+j.pelvis+j.knee
	var torque:float=body.x.cross(j.chest)+float(j.chest_turn)+body.pelvis_x.cross(j.pelvis)+float(j.pelvis_turn)+Vector2(body.p[body.KNEE_N]).cross(j.knee)
	check_tissue123(error<.003 and convergence<.003,"Signed-distance actual Jacobian converges at two resolved steps")
	check_tissue123(linear.length()<.000001 and absf(torque)<.00002,"Signed-distance equal and opposite total force/torque")
	tissue_max123.gradient=maxf(tissue_max123.gradient,error)
	tissue_rows123.append({"kind":"gradient","turn":turn,"edge":edge,"fraction":fraction,"relative_error":error,"fine_step_diagnostic_error":fine_error,"convergence":convergence,"derivatives":derivatives,"torque_residual":torque})

func kinetic123(body)->float:
	var value:float=.5*body.mass*body.v.length_squared()+.5*body.inertia*body.omega*body.omega+.5*body.pelvis_mass*body.pelvis_v.length_squared()+.5*body.pelvis_inertia*body.pelvis_omega*body.pelvis_omega
	for index in range(body.p.size()):value+=.5*body.vel[index].length_squared()/body.inv_mass[index]
	return value

func response_probe123(turn:float,edge:int,direction:float)->void:
	var body=make_tissue123(turn);pose_contact123(body,edge)
	var before_x:Vector2=body.x;var before_p:Vector2=body.pelvis_x;var before_k:Vector2=body.p[body.KNEE_N]
	var before_t:float=body.theta;var before_pt:float=body.pelvis_theta
	var contact:Dictionary=body._thigh_geometry123()
	check_tissue123(not contact.is_empty(),"Finite near-thigh contact is detected")
	if contact.is_empty():return
	body._abdominal_contact116(body.motor_step115/5.0)
	var dx:Vector2=body.x-before_x;var dp:Vector2=body.pelvis_x-before_p;var dk:Vector2=body.p[body.KNEE_N]-before_k
	var linear:Vector2=dx*body.mass+dp*body.pelvis_mass+dk/body.inv_mass[body.KNEE_N]
	var angular:float=before_x.cross(dx*body.mass)+body.inertia*(body.theta-before_t)+before_p.cross(dp*body.pelvis_mass)+body.pelvis_inertia*(body.pelvis_theta-before_pt)+before_k.cross(dk/body.inv_mass[body.KNEE_N])
	var scale:float=maxf(.001,body.thigh_normal_impulse123*body.motor_step115)
	check_tissue123(linear.length()<.001 and absf(angular)<.025,"Actual compression preserves linear and first-order angular momentum")
	check_tissue123(body.thigh_normal_impulse123>0.0 and body.thigh_normal_impulse123<=3000000.0/body.thigh_length123*body.motor_step115+.00001,"Finite shared normal force budget")
	contact=body._thigh_geometry123()
	body.vel[body.KNEE_N]=Vector2(contact.normal)*(80.0*direction/maxf(.01,float(contact.fraction)))
	var momentum:Vector2=body.linear_momentum();var angular_before:float=body.angular_momentum(Vector2.ZERO);var energy=kinetic123(body)
	body._abdominal_contact116(body.motor_step115,true)
	var lp:float=body.linear_momentum().distance_to(momentum)
	var ap:float=absf(body.angular_momentum(Vector2.ZERO)-angular_before)
	var gain=kinetic123(body)-energy
	check_tissue123(lp<.002 and ap<.05,"Actual contact damping preserves linear and angular momentum")
	check_tissue123(gain<=maxf(.01,energy*.000001),"Contact damping never increases kinetic energy")
	var fresh=make_tissue123(turn);pose_contact123(fresh,edge)
	var open_contact:Dictionary=fresh._thigh_geometry123()
	fresh.vel[fresh.KNEE_N]=Vector2(open_contact.normal)*100.0
	var open_before:Vector2=fresh.vel[fresh.KNEE_N]
	fresh._abdominal_contact116(fresh.motor_step115,true)
	check_tissue123(fresh.vel[fresh.KNEE_N]==open_before and fresh.v==Vector2.ZERO and fresh.pelvis_v==Vector2.ZERO,"No opening adhesion without normal load")
	tissue_max123.linear_position=maxf(tissue_max123.linear_position,linear.length())
	tissue_max123.angular_position=maxf(tissue_max123.angular_position,absf(angular))
	tissue_max123.linear_velocity=maxf(tissue_max123.linear_velocity,lp)
	tissue_max123.angular_velocity=maxf(tissue_max123.angular_velocity,ap)
	tissue_max123.energy_gain=maxf(tissue_max123.energy_gain,gain)
	tissue_rows123.append({"kind":"response","turn":turn,"edge":edge,"direction":direction,"position_scale":scale,"linear_position":linear.length(),"angular_position":angular,"linear_velocity":lp,"angular_velocity":ap,"energy_change":gain})

func corner_probe123(body)->void:
	for index in range(body.thigh_hull123.size()):
		var outward:Vector2=(body.thigh_normals123[index]+body.thigh_normals123[(index-1+body.thigh_normals123.size())%body.thigh_normals123.size()]).normalized()
		var point:Vector2=body.x+(body.thigh_hull123[index]+outward*5.0).rotated(body.theta)
		var sample:Dictionary=body._chest_sample123(point)
		check_tissue123(absf(float(sample.distance)-5.0)<.0001 and Vector2(sample.normal).dot(outward.rotated(body.theta))>.99999,"Convex corner uses matching closest point and normal")

func separation_probe123(body)->void:
	body.pelvis_x=body.x+Vector2(500,0)
	body.p[body.KNEE_N]=body.pelvis_x+Vector2(40,0)
	body.p[body.KNEE_F]=body.x
	var old_x:Vector2=body.x;var old_p:Vector2=body.pelvis_x
	check_tissue123(body._thigh_geometry123().is_empty(),"Far-leg projected overlap is excluded")
	body._abdominal_contact116(body.motor_step115/5.0)
	check_tissue123(body.x==old_x and body.pelvis_x==old_p,"Separated near leg creates no contact force")

func trunk_hulls123(body)->Array:
	var chest=PackedVector2Array();var pelvis=PackedVector2Array()
	for q in body.thigh_hull123:chest.append(body.x+Vector2(q).rotated(body.theta))
	for q in body.trunk_hull123:pelvis.append(body.pelvis_x+Vector2(q).rotated(body.pelvis_theta))
	return [chest,pelvis]

func polygon_area123(poly:PackedVector2Array)->float:
	var sum=0.0
	for i in range(poly.size()):sum+=poly[i].cross(poly[(i+1)%poly.size()])
	return absf(sum)*.5

func closed_waist_probe123(turn:float,flexion:float)->void:
	var body=make_tissue123(turn)
	body.pelvis_theta=body.down0.angle()-PI*.5+turn-body.facing*flexion
	body.pelvis_x=body.x+Vector2(body.waist_chest).rotated(body.theta)-Vector2(body.waist_pelvis).rotated(body.pelvis_theta)
	var hulls=trunk_hulls123(body);var area=0.0
	for polygon in Geometry2D.intersect_polygons(hulls[0],hulls[1]):area+=polygon_area123(polygon)
	var contact:Dictionary=body._trunk_geometry123()
	check_tissue123(contact.is_empty()==(area<.0001),"SAT agrees with independent clipped hard-outline intersection")
	check_tissue123(absf(body.spine_flex()-flexion)<.00001,"Closed-waist geometric probe uses actual requested flexion")
	trunk_rows123.append({"kind":"closed_waist","facing":body.facing,"turn":turn,"flexion":flexion,"overlap_area":area,"contact":contact})

func pose_trunk123(body,edge:int)->void:
	var a:Vector2=body.thigh_hull123[edge];var b:Vector2=body.thigh_hull123[(edge+1)%body.thigh_hull123.size()]
	var normal:Vector2=body.thigh_normals123[edge].rotated(body.theta)
	var q:Vector2=body.x+((a+b)*.5).rotated(body.theta)
	body.pelvis_theta=body.theta+.37
	var projection=INF;var selected=Vector2.ZERO
	for local in body.trunk_hull123:
		var rotated:Vector2=Vector2(local).rotated(body.pelvis_theta)
		if rotated.dot(normal)<projection:projection=rotated.dot(normal);selected=rotated
	body.pelvis_x=q-normal*2.0-selected

func trunk_gradient123(turn:float,edge:int)->void:
	var body=make_tissue123(turn);pose_trunk123(body,edge)
	var c:Dictionary=body._trunk_geometry123()
	check_tissue123(not c.is_empty(),"Actual hard-outline face overlap detected")
	if c.is_empty():return
	var j:Dictionary=body._trunk_jacobian123(c)
	var expected=[j.chest.x,j.chest.y,j.chest_turn,j.pelvis.x,j.pelvis.y,j.pelvis_turn]
	var error=0.0;var convergence=0.0;var derivatives:Array=[];var feature_stable=true
	for i in range(6):
		var old=coordinate123(body,i);var steps=[.01,.02] if i not in [2,5] else [.002,.004]
		var samples:Array=[];var selected_samples:Array=[];var scale=maxf(1.0,absf(expected[i]))
		for epsilon in steps:
			set_coordinate123(body,i,old+epsilon);var plus_coordinate=coordinate123(body,i)
			var plus=body._trunk_gap123(c.reference,c.edge,c.vertex);var plus_selected:Dictionary=body._trunk_geometry123()
			set_coordinate123(body,i,old-epsilon);var minus_coordinate=coordinate123(body,i)
			var minus=body._trunk_gap123(c.reference,c.edge,c.vertex);var minus_selected:Dictionary=body._trunk_geometry123()
			set_coordinate123(body,i,old)
			for selected in [plus_selected,minus_selected]:
				if selected.is_empty() or selected.reference!=c.reference or selected.edge!=c.edge or selected.vertex!=c.vertex:feature_stable=false
			samples.append((plus-minus)/(plus_coordinate-minus_coordinate))
			selected_samples.append((-float(plus_selected.get("depth",0.0))+float(minus_selected.get("depth",0.0)))/(plus_coordinate-minus_coordinate))
		for sample in samples:error=maxf(error,absf(sample-expected[i])/scale)
		convergence=maxf(convergence,absf(samples[0]-samples[1])/scale)
		derivatives.append({"coordinate":i,"analytic":expected[i],"numeric":samples,"reselected_numeric":selected_samples})
	var linear:Vector2=j.chest+j.pelvis
	var angular:float=body.x.cross(j.chest)+j.chest_turn+body.pelvis_x.cross(j.pelvis)+j.pelvis_turn
	check_tissue123(feature_stable,"Gradient fixture remains on actual selected SAT features")
	check_tissue123(error<.003 and convergence<.003,"Hard-trunk SAT Jacobian converges at two resolved steps")
	check_tissue123(linear.length()<.000001 and absf(angular)<.00002,"Hard-trunk Jacobian has reciprocal force and torque")
	var before_depth:float=c.depth;var before_normal:Vector2=j.pelvis
	var delta=.713;body.x=body.x.rotated(delta);body.pelvis_x=body.pelvis_x.rotated(delta);body.theta+=delta;body.pelvis_theta+=delta
	var rotated:Dictionary=body._trunk_geometry123();var rj:Dictionary=body._trunk_jacobian123(rotated)
	check_tissue123(absf(rotated.depth-before_depth)<.0001 and Vector2(rj.pelvis).distance_to(before_normal.rotated(delta))<.00001,"Whole-body rigid rotation preserves depth and rotates response")
	trunk_max123.gradient=maxf(trunk_max123.gradient,error);trunk_max123.convergence=maxf(trunk_max123.convergence,convergence)
	trunk_rows123.append({"kind":"gradient","turn":turn,"edge":edge,"contact":c,"relative_error":error,"convergence":convergence,"feature_stable":feature_stable,"derivatives":derivatives,"torque_residual":angular})

func trunk_response123(turn:float,edge:int,direction:float)->void:
	var body=make_tissue123(turn);pose_trunk123(body,edge)
	var bx:Vector2=body.x;var bp:Vector2=body.pelvis_x;var bt:float=body.theta;var bpt:float=body.pelvis_theta
	body._trunk_contact123(body.motor_step115/5.0)
	var dx:Vector2=body.x-bx;var dp:Vector2=body.pelvis_x-bp
	var linear:Vector2=dx*body.mass+dp*body.pelvis_mass
	var angular:float=bx.cross(dx*body.mass)+body.inertia*(body.theta-bt)+bp.cross(dp*body.pelvis_mass)+body.pelvis_inertia*(body.pelvis_theta-bpt)
	check_tissue123(linear.length()<.001 and absf(angular)<.025,"Finite hard-trunk compression preserves first-order linear/angular momentum")
	var c:Dictionary=body._trunk_geometry123();var j:Dictionary=body._trunk_jacobian123(c)
	body.pelvis_v=Vector2(j.pelvis)*80.0*direction
	var momentum:Vector2=body.linear_momentum();var am:float=body.angular_momentum(Vector2.ZERO);var energy=kinetic123(body)
	body._trunk_contact123(body.motor_step115,true)
	var lp:float=body.linear_momentum().distance_to(momentum);var ap:float=absf(body.angular_momentum(Vector2.ZERO)-am);var gain=kinetic123(body)-energy
	check_tissue123(lp<.002 and ap<.05,"Hard-trunk damping preserves linear/angular momentum")
	check_tissue123(gain<=maxf(.01,energy*.000001),"Hard-trunk damping does not increase kinetic energy")
	var fresh=make_tissue123(turn);pose_trunk123(fresh,edge)
	var fresh_j:Dictionary=fresh._trunk_jacobian123(fresh._trunk_geometry123())
	fresh.pelvis_v=Vector2(fresh_j.pelvis)*100.0;var open_before:Vector2=fresh.pelvis_v
	fresh._trunk_contact123(fresh.motor_step115,true)
	check_tissue123(fresh.pelvis_v==open_before and fresh.v==Vector2.ZERO and fresh.omega==0.0 and fresh.pelvis_omega==0.0,"Opening hard-trunk contact has no adhesion without load")
	for i in range(100):fresh._trunk_contact123(fresh.motor_step115/5.0)
	check_tissue123(fresh.trunk_impulse123>0.0 and fresh.trunk_impulse123<=3000000.0/fresh.trunk_length123*fresh.motor_step115+.00001,"Repeated hard-trunk sweeps share finite substep budget")
	trunk_max123.position_linear=maxf(trunk_max123.position_linear,linear.length());trunk_max123.position_angular=maxf(trunk_max123.position_angular,absf(angular))
	trunk_max123.velocity_linear=maxf(trunk_max123.velocity_linear,lp);trunk_max123.velocity_angular=maxf(trunk_max123.velocity_angular,ap);trunk_max123.energy_gain=maxf(trunk_max123.energy_gain,gain)
	trunk_rows123.append({"kind":"response","turn":turn,"edge":edge,"direction":direction,"linear_position":linear.length(),"angular_position":angular,"linear_velocity":lp,"angular_velocity":ap,"energy_change":gain,"budget":fresh.trunk_impulse123,"cap":3000000.0/fresh.trunk_length123*fresh.motor_step115})
