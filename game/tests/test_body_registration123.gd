extends "res://tests/support/body_contract123.gd"
## Production adaptation of test_experience123_c10_mass.gd: all 432 captures,
## conservation/geometry assertions and tolerances retained. Frozen old-body
## comparisons are replaced by captured-frame and transfer continuity oracles.
## No integration steps, contact-force changes or GPU/player acceptance claims.
const Catalogue123=CatalogueContract123
var model_script123:Script=ModelContract123
var body_script123:Script=BodyContract123
var rig_script123:Script=RigContract123
var fallen_script123:Script=FallenContract123
var checks123=0
var failures123:Array=[]
var rows123:Array=[]
var legacy_rows123:Array=[]
var extrema123={"chest_inertia_min":INF,"chest_inertia_max":0.0,"com_error":0.0,"linear_momentum_relative_error":0.0,"angular_momentum_relative_error":0.0,"energy_relative_error":0.0,"world_point_error":0.0,"point_velocity_error":0.0,"frame_error":0.0}

func _initialize()->void:call_deferred("run")
func check123(ok:bool,message:String)->void:
	checks123+=1
	if not ok and message not in failures123:failures123.append(message)

func run()->void:
	if not begin_contract123():quit(2);return
	var items=Catalogue123.load_items()
	var kit={"armor":"de_armor_0","helmet":"de_helmet_1","lance":"de_lance_long_1","shield":"de_shield_0","horse":"horse_bay","caparison":"caparison_none","crest":"crest_bend"}
	var armors=0
	for item in items:
		if str(item.get("slot",""))!="armor" or not str(item.id).contains("_armor_"):continue
		armors+=1;kit.armor=item.id
		var stats=Catalogue123.stats(items,kit)
		for facing in [1,-1]:
			for lean in [-1.0,0.0,1.0]:
				var model=model_script123.new("war",stats,stats,123401)
				var fighter:Dictionary=model.fighters[0]
				fighter.direction=facing;fighter.x=1000.0*facing;fighter.lane_y=32.0*facing
				fighter.lean=lean;fighter.guard=.5;fighter.aim=-.08;fighter.gait_phase=1.1;fighter.speed=340.0
				model._ensure_body115(0)
				var mounted=model.bodies115[0]
				check123(mounted.body.get_script()==body_script123,"Actual model factory body")
				var capture:Dictionary=mounted.captured
				for spin in [-4.0,0.0,4.0]:probe123(str(item.id),facing,lean,spin,capture)
				if str(item.id)=="de_armor_0" and lean!=0.0:
					legacy123(fighter)
					shared123(fighter,mounted)
	check123(armors==24,"All 24 actual armor captures included")
	check123(rows123.size()==432,"Exactly 432 actual capture/spin fixtures")
	check123(sources_unchanged_contract123(),"Production sources unchanged during regression")
	var report={"passed":failures123.is_empty(),"failures":failures123,"checks":checks123,"fixtures":rows123.size(),"extrema":extrema123,"rows":rows123,"legacy_rows":legacy_rows123,"sources":sources_contract123,"scope":"Actual production capture/build and render-registration mathematics only. No physics stepping, GPU screenshots or player experience validation. Historical old-body red/green comparisons excluded; render reference is the original capture."}
	if not finish_contract123(report):quit(2);return
	print("MASS123 fixtures=",rows123.size()," checks=",checks123," failures=",failures123.size())
	quit(0 if failures123.is_empty() else 1)

func perpendicular123(vector:Vector2)->Vector2:return Vector2(-vector.y,vector.x)

func probe123(armor:String,facing:int,lean:float,spin:float,capture:Dictionary)->void:
	var data:Dictionary=capture.data.duplicate(true)
	data.angular_velocity=spin;data.com_velocity=Vector2(413.2*facing,-72.5)
	for index in range(data.points.size()):data.velocities[index]=Vector2(data.com_velocity)+perpendicular123(Vector2(data.points[index])-Vector2(data.com))*spin
	var before=var_to_bytes(data)
	var body=body_script123.new();body.build(data)
	var repeated=body_script123.new();repeated.build(data)
	var tag=armor+"/"+str(facing)+"/"+str(lean)+"/"+str(spin)
	check123(before==var_to_bytes(data),tag+" capture input unchanged")
	check123(body.x==repeated.x and body.v==repeated.v and body.inertia==repeated.inertia,tag+" repeat build idempotent")
	var total=float(data.torso_mass)
	var size:Vector2=data.get("torso_size",Vector2(76,88))
	var whole_inertia=total*(size.x*size.x+size.y*size.y)/12.0
	var centre:Vector2=data.com
	var velocity:Vector2=data.com_velocity
	var com_error:float=((body.x*body.mass+body.pelvis_x*body.pelvis_mass)/total).distance_to(centre)
	var momentum:Vector2=body.v*body.mass+body.pelvis_v*body.pelvis_mass
	var linear_error=momentum.distance_to(velocity*total)/maxf(1.0,(velocity*total).length())
	var angular:float=(body.inertia+body.pelvis_inertia)*spin+(body.x-centre).cross(body.v*body.mass)+(body.pelvis_x-centre).cross(body.pelvis_v*body.pelvis_mass)
	var angular_error=absf(angular-whole_inertia*spin)/maxf(whole_inertia,absf(whole_inertia*spin))
	var energy:float=.5*body.mass*body.v.length_squared()+.5*body.pelvis_mass*body.pelvis_v.length_squared()+.5*(body.inertia+body.pelvis_inertia)*spin*spin
	var initial_energy=.5*total*velocity.length_squared()+.5*whole_inertia*spin*spin
	var energy_error=absf(energy-initial_energy)/maxf(1.0,initial_energy)
	check123(absf(body.mass+body.pelvis_mass-total)<.000001 and body.mass>0 and body.inertia>0,tag+" positive split, exact total mass")
	check123(com_error<.00025 and linear_error<.000001 and angular_error<.00001 and energy_error<.000001,tag+" COM, linear/angular momentum and kinetic energy")
	var hull=Geometry2D.convex_hull(body.corners)
	check123(Geometry2D.is_point_in_polygon(Vector2.ZERO,hull),tag+" chest COM inside retained chest hull")
	var point_error=0.0;var velocity_error=0.0
	for name in data.anchors:
		var point:Vector2=data.anchors[name]
		point_error=maxf(point_error,body.anchor(name).distance_to(point))
		velocity_error=maxf(velocity_error,body.anchor_velocity(name).distance_to(velocity+perpendicular123(point-centre)*spin))
	for index in range(body.p.size()):
		point_error=maxf(point_error,body.p[index].distance_to(data.points[index]))
		velocity_error=maxf(velocity_error,body.vel[index].distance_to(data.velocities[index]))
	for point in data.corners:
		var nearest=INF
		for corner in body.corners:nearest=minf(nearest,(body.x+corner).distance_to(point))
		for corner in body.pelvis_corners:nearest=minf(nearest,(body.pelvis_x+corner).distance_to(point))
		point_error=maxf(point_error,nearest)
	point_error=maxf(point_error,(body.x+body.waist_chest).distance_to(data.waist))
	point_error=maxf(point_error,(body.pelvis_x+body.waist_pelvis).distance_to(data.waist))
	check123(point_error<.00025 and velocity_error<.001,tag+" world anchors, hull, particles, waist and rigid velocity field preserved")
	var original=capture_frame_contract123(capture,facing)
	var corrected:Dictionary=rig_script123.body_pose(body,capture)
	var frame_error=frame_error123(original,corrected)
	check123(frame_error<.00025,tag+" body/head/flank/hands/legs/torso/shield initial render registration")
	extrema123.chest_inertia_min=minf(extrema123.chest_inertia_min,body.inertia)
	extrema123.chest_inertia_max=maxf(extrema123.chest_inertia_max,body.inertia)
	for pair in [["com_error",com_error],["linear_momentum_relative_error",linear_error],["angular_momentum_relative_error",angular_error],["energy_relative_error",energy_error],["world_point_error",point_error],["point_velocity_error",velocity_error],["frame_error",frame_error]]:extrema123[pair[0]]=maxf(extrema123[pair[0]],pair[1])
	rows123.append({"armor":armor,"facing":facing,"lean":lean,"spin":spin,"chest_mass":body.mass,"chest_inertia":body.inertia,"com_error":com_error,"linear_relative_error":linear_error,"angular_relative_error":angular_error,"energy_relative_error":energy_error,"point_error":point_error,"velocity_error":velocity_error,"frame_error":frame_error})

func transform_error123(a:Transform2D,b:Transform2D)->float:
	return maxf(a.origin.distance_to(b.origin),maxf(a.x.distance_to(b.x),a.y.distance_to(b.y)))

func frame_error123(a:Dictionary,b:Dictionary)->float:
	var result=0.0
	for key in ["head","body","flank","rider_origin","hand","shield_center","shield_grip"]:result=maxf(result,Vector2(a[key]).distance_to(b[key]))
	for key in ["pelvis_frame","shield_transform"]:result=maxf(result,transform_error123(a[key],b[key]))
	for key in ["torso_transform","pelvis_deform","shield_transform"]:result=maxf(result,transform_error123(a.pose[key],b.pose[key]))
	for side in ["left","right"]:
		for key in ["shoulder","elbow","hand"]:result=maxf(result,Vector2(a.pose[side][key]).distance_to(b.pose[side][key]))
	for side in ["near","far"]:
		for key in ["hip","knee","ankle","foot","bar","stirrup"]:result=maxf(result,Vector2(a.legs[side][key]).distance_to(b.legs[side][key]))
	return result

func legacy123(fighter:Dictionary)->void:
	var event={"zone":"body","impulse":65.0,"direction":-int(fighter.direction),"defender_speed":fighter.speed,"ko_reason":"impact"}
	var source:Dictionary=fighter.get("_body_pose115",{}).duplicate(true)
	var candidate=fallen_script123.new()
	root.add_child(candidate)
	candidate.setup(fighter,event)
	candidate.set_process(false)
	# Retain the original unsynchronized-pose continuity check and its .001
	# gate. Diagnostics distinguish it from the frozen C10 old/new comparison,
	# whose two references had both already called _update_pose.
	var origin:Vector2=candidate.position
	var old_points:PackedVector2Array=candidate.body_points().duplicate()
	var before_diagnostics=legacy_frame_diagnostics123(candidate,source)
	check123(bool(before_diagnostics.has_source_frame),"Legacy mounted source frame exists")
	check123(float(before_diagnostics.shield_to_source)<.001,"Legacy initial shield stays at captured world grip")
	check123(float(before_diagnostics.shield_collision_to_render_error)<.001,"Legacy initial shield collider matches rendering")
	var before_shield=candidate.initial_pose.get("shield_transform",Transform2D.IDENTITY)
	candidate._sync_from_body()
	candidate._update_pose()
	check123(candidate.position.distance_to(candidate.capture_origin115)<.00025,"Legacy fallen initial origin preserved")
	var new_points:PackedVector2Array=candidate.body_points()
	var error=0.0
	var region_errors:Dictionary={}
	var differences:Array=[]
	check123(old_points.size()==new_points.size(),"Legacy rendered hull sample count")
	for index in range(mini(old_points.size(),new_points.size())):
		var old_world=origin+old_points[index]
		var new_world=candidate.position+new_points[index]
		var distance=old_world.distance_to(new_world)
		var region=legacy_region123(candidate,index)
		error=maxf(error,distance)
		region_errors[region]=maxf(float(region_errors.get(region,0.0)),distance)
		if distance>=.001:differences.append({"index":index,"region":region,"distance":distance,"before":[old_world.x,old_world.y],"after":[new_world.x,new_world.y]})
	check123(error<.001,"Legacy fallen world hull registration preserved")
	var after_diagnostics=legacy_frame_diagnostics123(candidate,source)
	check123(bool(after_diagnostics.has_source_frame),"Legacy synchronized source frame exists")
	check123(float(after_diagnostics.shield_to_source)<.001,"Legacy synchronized shield stays at captured world grip")
	check123(float(after_diagnostics.shield_collision_to_render_error)<.001,"Legacy synchronized shield collider matches rendering")
	differences.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.distance)>float(b.distance))
	var changed= differences.size()
	if differences.size()>16:differences.resize(16)
	legacy_rows123.append({"armor":"de_armor_0","facing":int(fighter.direction),"lean":float(fighter.lean),"sample_count":new_points.size(),"unsynced_world_hull_error":error,"original_gate":.001,"region_errors":region_errors,"changed_samples":changed,"largest_differences":differences,"before":before_diagnostics,"after":legacy_frame_diagnostics123(candidate,source),"capture_origin":[origin.x,origin.y],"initial_shield_origin":[before_shield.origin.x,before_shield.origin.y]})
	candidate.free()

func legacy_region123(fallen,index:int)->String:
	var end=RigContract123.head_outline115(fallen.fighter.stats).size()
	if index<end:return "head"
	end+=fallen.TORSO_OUTLINE114.size()
	if index<end:return "torso"
	end+=24
	if index<end:return "arms"
	end+=fallen.shield_contact_outline113.size()
	if index<end:return "shield"
	if index<fallen.boot_points_start115:return "legs"
	return "boots"

func legacy_frame_diagnostics123(fallen,source:Dictionary)->Dictionary:
	# All values are observational; no frame or body coordinates are changed.
	var frame=Transform2D(fallen.rotation,fallen.position)
	var pose:Dictionary=fallen.visual.detached_pose
	var shield:Transform2D=RigContract123.shield_pose_transform(pose,fallen.fighter)
	var physical_shield=0.0
	var extension:Dictionary=fallen.body.extensions.shield
	for index in range(mini(extension.offsets.size(),fallen.shield_contact_outline113.size())):
		var physical:Vector2=fallen.body._extension_point(extension,false,extension.offsets[index])
		var drawn:Vector2=frame*shield*fallen.shield_contact_outline113[index]
		physical_shield=maxf(physical_shield,physical.distance_to(drawn))
	var result={"shield_collision_to_render_error":physical_shield,"has_source_frame":not source.is_empty()}
	if source.is_empty():return result
	result.torso_to_source=transform_error123(frame*Transform2D(pose.torso_transform),source.pose.torso_transform)
	result.shield_to_source=transform_error123(frame*shield,source.shield_transform)
	result.head_to_source=transform_error123(frame*RigContract123.head_transform(pose,fallen.fighter),RigContract123.head_transform(source.pose,fallen.fighter))
	var arms=0.0;var legs=0.0
	for side in ["left","right"]:
		for key in ["shoulder","elbow","hand"]:arms=maxf(arms,(frame*Vector2(pose[side][key])).distance_to(source.pose[side][key]))
	var mirror=Vector2(int(fallen.fighter.direction),1)
	for side in ["near","far"]:
		for key in ["hip","knee","ankle","foot","bar","stirrup"]:legs=maxf(legs,(frame*(Vector2(fallen.visual.detached_legs[side][key])*mirror)).distance_to(source.legs[side][key]))
	result.arms_to_source=arms;result.legs_to_source=legs
	return result

func body_state123(body)->PackedByteArray:
	return var_to_bytes([body.x,body.v,body.theta,body.omega,body.pelvis_x,body.pelvis_v,body.pelvis_theta,body.pelvis_omega,body.p,body.vel,body.mass,body.inertia,body.pelvis_mass,body.pelvis_inertia])

func shared123(fighter:Dictionary,mounted)->void:
	# Exercise the actual transfer API without integrating or authoring motion.
	var original=mounted.body
	var before=body_state123(original)
	var capture:Dictionary=mounted.captured
	mounted.detached=true
	var shared:Dictionary=mounted.take_body()
	check123(not shared.is_empty() and mounted.body==null,"Shared body transfer releases mounted ownership")
	if shared.is_empty():return
	var event={"zone":"body","impulse":65.0,"direction":-int(fighter.direction),"defender_speed":fighter.speed,"ko_reason":"impact"}
	var fallen=fallen_script123.new()
	root.add_child(fallen)
	fallen.setup(fighter,event,null,shared)
	fallen.set_process(false)
	check123(fallen.body==original and before==body_state123(fallen.body),"Shared body transfer retains identity, mass, inertia, positions and velocities")
	check123(fallen.position.distance_to(capture.origin)<.00025,"Shared fallen initial origin preserved")
	var frame=Transform2D(fallen.rotation,fallen.position)
	var pose:Dictionary=fallen.visual.detached_pose
	var error=transform_error123(frame*Transform2D(pose.torso_transform),capture.pose.torso_transform)
	error=maxf(error,transform_error123(frame*Transform2D(pose.shield_transform),capture.shield_frame))
	for side in ["left","right"]:
		for key in ["shoulder","elbow","hand"]:error=maxf(error,(frame*Vector2(pose[side][key])).distance_to(capture.pose[side][key]))
	var mirror=Vector2(int(fighter.direction),1)
	for side in ["near","far"]:
		for key in ["hip","knee","ankle","foot","bar","stirrup"]:error=maxf(error,(frame*(Vector2(fallen.visual.detached_legs[side][key])*mirror)).distance_to(capture.legs[side][key]))
	check123(error<.001,"Shared fallen captured world geometry preserved")
	fallen.free()
