extends "test_rules115.gd"
## Controlled real rule contacts at real body points. Both horses have the
## stated speed; no injury, support loss or upward launch is forced by QA.
var solver117=""
const Fallen117=preload("res://scripts/visual/fallen_rider.gd")

func run115() -> void:
	var first=0;var count=24;var folder="";var selected=[];var angles=false;var accept_rest=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report=arg.trim_prefix("--report=")
		if arg.begins_with("--solver="):solver117=arg.trim_prefix("--solver=")
		if arg.begins_with("--first="):first=int(arg.trim_prefix("--first="))
		if arg.begins_with("--count="):count=clampi(int(arg.trim_prefix("--count=")),1,72)
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--ids="):
			for value in arg.trim_prefix("--ids=").split(","):selected.append(int(value))
		if arg=="--angles":angles=true
		if arg=="--enforce-rest":accept_rest=true
	if report.is_empty() or FileAccess.file_exists(report) or not "--test-profile" in OS.get_cmdline_user_args() or OS.get_environment("GALUMU_MEMORY_BOUND")=="":quit(2);return
	if not folder.is_empty():
		if DisplayServer.get_name()=="headless" or DirAccess.dir_exists_absolute(folder):quit(2);return
		DirAccess.make_dir_recursive_absolute(folder)
		root.size=Vector2i(1280,720);root.content_scale_size=root.size
		RenderingServer.set_default_clear_color(Color("21382f"))
	items=Catalogue.load_items()
	var cases=[]
	# Alternate facings adjacently. Each row changes one physical factor.
	for tier in [0,3,5]:
		for zone in ["head","body","flank","shield"]:
			for speed in [210.0,350.0,480.0]:
				for facing in [1,-1]:cases.append({"tier":tier,"zone":zone,"speed":speed,"facing":facing})
	if angles:
		cases=[]
		for tier in [0,5]:
			for zone in ["head","body","shield"]:
				for speed in [350.0,480.0]:
					for elevation in [-.30,0.0,.30]:
						for facing in [1,-1]:cases.append({"tier":tier,"zone":zone,"speed":speed,"facing":facing,"elevation":elevation})
	var records=[]
	if selected.is_empty():selected=range(first,mini(cases.size(),first+count))
	for id in selected:
		if id<0 or id>=cases.size():failures.append("Invalid case "+str(id));continue
		var setup:Dictionary=cases[id]
		var row:Dictionary=await measure117(id,setup,folder)
		if accept_rest and float(row.detached_at)>=0.0:
			check(float(row.settled_at)>=0.0 and float(row.settled_at)<=4.000001,"Four-second physical rest "+str(id))
			check(not bool(row.unsupported_leg) and float(row.support_gap)<14.0,"Supported physical rest "+str(id))
		records.append(row)
		FileAccess.open(report+".partial",FileAccess.WRITE).store_string(JSON.stringify({"cases":records,"failures":failures},"\t"))
	FileAccess.open(report,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"cases":records,"four_second_acceptance":accept_rest,
		"scope":"Fixed-point production damage/impulse/support then same-body free fall; no sweep accuracy, AI balance, real input or human-feel claim."},"\t"))
	print("IMPACT117 cases=",records.size()," failures=",failures)
	quit(0 if failures.is_empty() else 1)

func measure117(id:int,setup:Dictionary,folder:String) -> Dictionary:
	var stats=kit(int(setup.tier),"eng_shield_"+str(setup.tier))
	var m=Model.new("war",stats,stats,11710+id)
	m.phase="charge";m.drain_events()
	for index in range(2):
		var f:Dictionary=m.fighters[index]
		f.x=0.0 if index==1 else -4000.0*int(setup.facing)
		f.lane_y=0.0;f.direction=int(setup.facing) if index==1 else -int(setup.facing)
		f.speed=setup.speed;f.gait_moving=true;f.gait_phase=.5;f.aim=0.0;f.guard=.5;f.acted=true;f.lance_stability=1.0
		m._ensure_body115(index)
		if not solver117.is_empty():m.bodies115[index].body=load("res://tests/test_solver_pair115.gd").clone_body115(m.bodies115[index].body,load(solver117))
	for tick in range(120):advance115(m,1.0/120.0)
	var f:Dictionary=m.fighters[1]
	check(not f.unseated,"Warm-up support "+str(id))
	var physical=m.bodies115[1]
	var body=physical.body
	var start_com:Vector2=body.system_centre()
	var before_momentum:Vector2=body.linear_momentum()
	var shape={"mass":body.total_mass(),"chest_inertia":body.inertia,"pelvis_inertia":body.pelvis_inertia,"shield_inertia":body.shield_inertia115,
		"left_upper":body.anchor("shoulder_l").distance_to(body.p[Body115.ELBOW_L]),"left_fore":body.p[Body115.ELBOW_L].distance_to(body.p[Body115.HAND_L]),
		"right_upper":body.anchor("shoulder_r").distance_to(body.p[Body115.ELBOW_R]),"right_fore":body.p[Body115.ELBOW_R].distance_to(body.p[Body115.HAND_R]),
		"spine":body.spine_flex(),"pelvis_offset":body.pelvis_x-Vector2(physical.last_support.saddle),"shield_relative_com":body.p[Body115.HAND_L]-start_com}
	var event=contact117(m,setup)
	var stage=Node2D.new();root.add_child(stage)
	var rider=null
	if not folder.is_empty():
		rider=load("res://scripts/visual/rider_view.gd").new();rider.fighter=f;stage.add_child(rider);rider.set_process(false)
		stage.scale=Vector2.ONE*1.45;stage.position.y=590
		var floor_line=Line2D.new();floor_line.points=PackedVector2Array([Vector2(-10000,12),Vector2(10000,12)]);floor_line.width=1;floor_line.default_color=Color("ad9b65");stage.add_child(floor_line)
	var actor=null;var detach=-1.0;var settle=-1.0;var transfer_error=0.0;var landing=-1.0;var landing_x=0.0
	var detach_com=Vector2.ZERO;var detach_velocity=Vector2.ZERO;var min_y=start_com.y;var ground_travel=0.0;var ground_turn=0.0
	var previous_com=start_com;var previous_angle=float(body.theta);var traces=[];var delivered_momentum=Vector2.ZERO
	var visible_floor_peak=0.0;var visible_floor_final=0.0
	var impact_min_y:float=start_com.y;var post_contact_travel=0.0;var post_contact_turn=0.0
	for tick in range(960):
		if actor==null:
			advance115(m,1.0/120.0)
			if tick==6:delivered_momentum=body.linear_momentum()-before_momentum
			if physical.detached:
				detach=(tick+1)/120.0;detach_com=body.system_centre();detach_velocity=body.linear_momentum()/body.total_mass();min_y=detach_com.y
				var old_points=body.p.duplicate();var old_velocity=body.vel.duplicate()
				var payload=m.take_body115(1)
				actor=Fallen117.new();stage.add_child(actor);actor.setup(f,event,null,payload)
				actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
				check(actor.body==body,"Same-body transfer "+str(id))
				for i in range(Body115.COUNT):transfer_error=maxf(transfer_error,maxf(old_points[i].distance_to(body.p[i]),old_velocity[i].distance_to(body.vel[i])))
		else:actor.advance(1.0/120.0)
		if actor!=null:
			visible_floor_final=maxf(0.0,actor.position.y+actor.lowest_body_point()-actor.ground_y)
			visible_floor_peak=maxf(visible_floor_peak,visible_floor_final)
		var com:Vector2=body.system_centre()
		impact_min_y=minf(impact_min_y,com.y)
		if actor!=null:
			min_y=minf(min_y,com.y)
			if not body.contacts.is_empty():
				if landing<0:landing=actor.age;landing_x=com.x
				ground_travel+=absf(com.x-previous_com.x)
				ground_turn+=absf(wrapf(float(body.theta)-previous_angle,-PI,PI))
			if landing>=0:
				post_contact_travel+=absf(com.x-previous_com.x)
				post_contact_turn+=absf(wrapf(float(body.theta)-previous_angle,-PI,PI))
		if tick%12==0:
			var joint_angles={}
			for joint in body.fast_joints115:joint_angles[joint.name]=body._fast_flex115(joint)
			traces.append({"time":(tick+1)/120.0,"detached":actor!=null,"com":com,"com_velocity":body.linear_momentum()/body.total_mass(),
				"theta":body.theta,"omega":body.omega,"spine":body.spine_flex(),"kinetic":kinetic117(body),"contacts":body.contacts.keys(),
				"rest":body.rest,"shield_omega":body.shield_omega115,"points":body.p.duplicate(),"velocities":body.vel.duplicate(),
				"joints":joint_angles,"shoulder_left":body.anchor("shoulder_l"),"shoulder_right":body.anchor("shoulder_r"),"tone":body.tone,
				"shield_centre":body._extension_point(body.extensions.shield,false,body.shield_centre115)})
		previous_com=com;previous_angle=float(body.theta)
		if not folder.is_empty() and tick%24==0:
			if rider!=null:
				rider.visible=actor==null;rider.position=Vector2(f.x,f.lane_y);rider._process(1.0/120.0)
			stage.position.x=640-com.x*1.45
			await process_frame;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder+"/case%03d-t%03d.png"%[id,tick])
		if actor!=null and actor.settled:settle=actor.age;break
		if actor==null and tick>=360:break
		if actor!=null and actor.age>=6.0:break
	var com:Vector2=body.system_centre()
	check(transfer_error<.001,"Continuous transfer "+str(id))
	check(com.is_finite(),"Finite trajectory "+str(id))
	var row=setup.duplicate()
	row.merge({"id":id,"shape":shape,"impulse":event.impulse,"damage":event.damage,"dead":f.dead,"unconscious":f.unconscious,"detached_at":detach,"detach_com":detach_com,"detach_velocity":detach_velocity,
		"early_momentum_change":delivered_momentum,"settled_at":settle,"landing_age":landing,"flight_rise":maxf(0.0,detach_com.y-min_y) if actor!=null else 0.0,
		"impact_rise":maxf(0.0,start_com.y-impact_min_y),"post_contact_travel":post_contact_travel,"post_contact_turn":post_contact_turn,
		"ground_measurement_scope":"ground_travel/turn count only steps with active contact; post_contact_* include subsequent airborne bounces; impact_rise starts at the hit, flight_rise at support loss.",
		"landing_x":landing_x,"ground_displacement":com.x-landing_x if landing>=0 else 0.0,"ground_travel":ground_travel,"ground_turn":ground_turn,
		"transfer_error":transfer_error,"support_gap":actor.support_gap() if actor!=null else 0.0,"unsupported_leg":actor._unsupported_leg115() if actor!=null else false,
		"visible_floor_peak":visible_floor_peak,"visible_floor_final":visible_floor_final,
		"final_kinetic":kinetic117(body),"trace":traces})
	stage.free()
	return row

func contact117(model,setup:Dictionary) -> Dictionary:
	var zone=str(setup.zone);var elevation=float(setup.get("elevation",0.0));var f:Dictionary=model.fighters[1]
	var point=Model.head_position(f) if zone=="head" else Model.body_position(f) if zone=="body" else Model.flank_position(f) if zone=="flank" else Model.shield_transform(f)*Vector2.ZERO
	var event={"type":"hit","zone":zone,"attacker":0,"defender":1,"speed":float(setup.speed)*2.0,"position":point,
		"head_incidence":1.0,"combat_elevation":elevation,"shaft_alignment":cos(elevation),"eccentricity":0.0,"shield_region":"center","lever":0.0}
	model._apply_contact(event)
	return event

func kinetic117(body) -> float:
	var value=.5*body.mass*body.v.length_squared()+.5*body.inertia*body.omega*body.omega
	value+=.5*body.pelvis_mass*body.pelvis_v.length_squared()+.5*body.pelvis_inertia*body.pelvis_omega*body.pelvis_omega
	for i in range(Body115.COUNT):value+=.5*body.vel[i].length_squared()/body.inv_mass[i]
	value+=.5*body.shield_inertia115*body.shield_omega115*body.shield_omega115
	for foot in body.feet115.values():value+=.5*float(foot.inertia)*float(foot.omega)*float(foot.omega)
	return value
