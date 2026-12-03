extends SceneTree
## Synthetic paired geometry fixtures, not natural matches or visual approval.
## --solver=<candidate match_B/C/D.gd> selects the whole Model/Mounted/Rig chain.
## --expect=mirror (default) enforces mirror invariants; asymmetric/observe are
## explicit diagnostic modes. Always read symmetry_passed separately from passed.
const Catalogue122=preload("res://scripts/core/catalogue.gd")
const EXPECTED_PAIRS122=54
const POSITION_TOLERANCE122=.002
const ANGLE_TOLERANCE122=.0002
var report_path122=""
var solver_path122="res://scripts/core/joust_match.gd"
var expectation122="mirror"
var manifest_path122=""
var candidate_provenance122:Dictionary={}
var factory122
var failures122:Array=[]
var rows122:Array=[]
var checks122=0
var completed122=0

func _initialize()->void:call_deferred("run")

func check122(value:bool,message:String)->void:
	checks122+=1
	if not value and message not in failures122:failures122.append(message)

func vector122(value:Vector2)->Array:return [value.x,value.y]

func source122(path:String)->Dictionary:
	return {"path":path,"sha256":FileAccess.get_sha256(path)}

func run()->void:
	var arguments={}
	for argument in OS.get_cmdline_user_args():
		for key in ["report","solver","expect","input"]:
			if argument.begins_with("--"+key+"="):
				if arguments.has(key):push_error("ARM_GEOMETRY122 duplicate argument: "+key);quit(2);return
				arguments[key]=argument.trim_prefix("--"+key+"=")
	report_path122=str(arguments.get("report",""))
	solver_path122=str(arguments.get("solver",solver_path122))
	expectation122=str(arguments.get("expect",expectation122))
	manifest_path122=str(arguments.get("input",""))
	var state=root.get_node_or_null("GameState")
	if report_path122.is_empty() or FileAccess.file_exists(report_path122) or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():quit(2);return
	if expectation122 not in ["mirror","asymmetric","observe"]:push_error("ARM_GEOMETRY122 invalid --expect");quit(2);return
	var allowed=["res://scripts/core/joust_match.gd"]
	for variant in ["B","C","D"]:allowed.append("E:/GALUMU/docs/development/logs/experience122-mirror-candidates/match_"+variant+".gd")
	if not manifest_path122.is_empty():
		if not verify_manifest122():quit(2);return
		allowed.append(solver_path122)
	if solver_path122 not in allowed:push_error("ARM_GEOMETRY122 unregistered candidate path");quit(2);return
	factory122=load(solver_path122)
	if factory122==null or not factory122.can_instantiate():check122(false,"Model factory could not instantiate");finish122();return
	var kits={
		"starter":{"armor":"de_armor_0","helmet":"fr_helmet_1","lance":"lance_long","shield":"shield_basic","horse":"horse_cob","caparison":"caparison_none","crest":"crest_bend"},
		"heavy":{"armor":"de_armor_5","helmet":"de_helmet_5","lance":"de_lance_stout_5","shield":"de_shield_5","horse":"horse_steady","caparison":"caparison_none","crest":"crest_bend"}}
	for kit in kits:
		for slot in kits[kit]:
			var item=Catalogue122.find(state.items,str(kits[kit][slot]))
			if item.is_empty() or str(item.get("slot",""))!=str(slot):check122(false,"Missing kit item: "+str(kits[kit][slot]));finish122();return
		var stats=Catalogue122.stats(state.items,kits[kit])
		for lean in [-1.0,0.0,.66]:
			for aim in [-.68,-.08,.58]:
				for guard in [0.0,.43,1.0]:
					var before=rows122.size()
					pair122(str(kit),stats,lean,aim,guard)
					if rows122.size()!=before+1:check122(false,"Geometry entry returned without a completed pair");finish122();return
					completed122+=1
	finish122()

func verify_manifest122()->bool:
	var prefix="E:/GALUMU/docs/development/logs/experience122-"
	if manifest_path122!=manifest_path122.simplify_path() or not manifest_path122.begins_with(prefix):return false
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(manifest_path122))
	if not manifest is Dictionary:return false
	var chosen:Dictionary={}
	var found=0
	for item in manifest.get("candidates",{}).values():
		if str(item.get("model_path",""))==solver_path122:chosen=item;found+=1
	if found!=1:return false
	for path in manifest.get("sources",{}):
		if FileAccess.get_sha256("E:/GALUMU/"+str(path)).to_lower()!=str(manifest.sources[path]).to_lower():return false
	var checked:Dictionary={}
	for item in chosen.get("files",{}).values():
		var path=str(item.get("path",""))
		if path!=path.simplify_path() or not path.begins_with(prefix):return false
		var sha=FileAccess.get_sha256(path)
		if sha.is_empty() or sha.to_lower()!=str(item.get("sha256","")).to_lower():return false
		checked[path]=sha
	if not checked.has(solver_path122):return false
	candidate_provenance122={"manifest":manifest_path122,"manifest_sha256":FileAccess.get_sha256(manifest_path122),"files":checked,"sources":manifest.sources}
	return true

func pair122(kit:String,stats:Dictionary,lean:float,aim:float,guard:float)->void:
	var model=factory122.new("arena",stats,stats,122701)
	if model==null:check122(false,"Model initialization failed");return
	var speed=0.0 if rows122.size()%2==0 else 420.0
	var observations:Array=[]
	for side in range(2):
		var fighter:Dictionary=model.fighters[side]
		# Explicit mirrored fixture: remove the match's different starting gait
		# phases/lanes so only arm registration is compared. No result is played.
		fighter.x=0.0;fighter.prev_x=0.0;fighter.lane_y=0.0
		fighter.lean=lean;fighter.aim=aim;fighter.guard=guard;fighter.guard_target=guard
		fighter.speed=speed;fighter.gait_phase=.7;fighter.gait_moving=speed>0.0
		fighter.pose_clock113=0.0;fighter.motion_drive=.25 if speed>0.0 else 0.0
		model._ensure_body115(side)
		var rider=model.bodies115[side]
		if rider==null or rider.body==null:check122(false,"Body was not initialized through the selected factory");return
		var body=rider.body
		var bound_rig=rider.get_script().get_script_constant_map().get("Rig")
		var expected_rig="res://scripts/core/rider_rig115.gd" if solver_path122.begins_with("res://") else solver_path122.replace("match_","rig_")
		if bound_rig==null:check122(false,"Mounted candidate has no explicit Rig binding");return
		check122(bound_rig.resource_path==expected_rig,"Mounted capture resolved a different Rig than the selected target candidate")
		var pose:Dictionary=rider.previous_targets.pose
		var inverse:Transform2D=Transform2D(pose.torso_transform).affine_inverse()
		var facing=int(fighter.direction)
		var arms={}
		for anatomical in ["left","right"]:
			var elbow=body.ELBOW_L if anatomical=="left" else body.ELBOW_R
			var hand=body.HAND_L if anatomical=="left" else body.HAND_R
			var offset=0 if anatomical=="left" else 2
			var name="shoulder_l" if anatomical=="left" else "shoulder_r"
			var arm:Dictionary=pose[anatomical]
			check122(body.bones[offset][0]==name and int(body.bones[offset][1])==elbow and int(body.bones[offset+1][0])==elbow and int(body.bones[offset+1][1])==hand,"Anatomical bone roles changed")
			check122(Vector2(arm.shoulder).distance_to(body.anchor(name))<POSITION_TOLERANCE122,"Captured shoulder differs from actual body anchor")
			check122(Vector2(arm.elbow).distance_to(body.p[elbow])<POSITION_TOLERANCE122 and Vector2(arm.hand).distance_to(body.p[hand])<POSITION_TOLERANCE122,"Captured elbow/hand differs from target points")
			check122(absf(float(body.bones[offset][2])-body.fast_bones115[offset].length)<.000001 and absf(float(body.bones[offset+1][2])-body.fast_bones115[offset+1].length)<.000001,"Registered and compiled bone lengths differ")
			var joints=[]
			for index in [offset,offset+1]:
				var joint:Dictionary=body.joints[index]
				joints.append({"name":joint.name,"captured":joint.captured,"lo":joint.lo,"hi":joint.hi})
			arms[anatomical]={"role":"shield" if anatomical=="left" else "lance",
				"shoulder":vector122((inverse*Vector2(arm.shoulder))*Vector2(facing,1)),
				"elbow":vector122((inverse*Vector2(arm.elbow))*Vector2(facing,1)),
				"hand":vector122((inverse*Vector2(arm.hand))*Vector2(facing,1)),
				"shoulder_hand_distance":Vector2(arm.shoulder).distance_to(arm.hand),"projection":arm.projection,
				"registered_lengths":[body.bones[offset][2],body.bones[offset+1][2]],"joints":joints}
		check122(int(body.extensions.shield.a)==body.ELBOW_L and int(body.extensions.shield.b)==body.HAND_L,"Shield extension left-hand role changed")
		var display=body.display_points()
		check122(Vector2(rider.snapshot.pose.left.hand).distance_to(display[body.HAND_L])<POSITION_TOLERANCE122 and Vector2(rider.snapshot.pose.right.hand).distance_to(display[body.HAND_R])<POSITION_TOLERANCE122,"Snapshot swaps anatomical hands")
		check122(Vector2(rider.snapshot.hand).distance_to(rider.snapshot.pose.right.hand)<POSITION_TOLERANCE122 and Vector2(rider.snapshot.shield_grip).distance_to(rider.snapshot.pose.left.hand)<POSITION_TOLERANCE122,"Weapon/grip anchor detached from its anatomical hand")
		var initial_lengths:Array=[]
		for index in range(4):initial_lengths.append(body.bones[index][2])
		var observed={"side":side,"facing":facing,"arms":arms,"shield_rest_reference_facing":body.shield_rest_reference122*facing,
			"shield_extension_angle0":body.extensions.shield.angle0,"mounted_source":source122(rider.get_script().resource_path),
			"rig_source":source122(bound_rig.resource_path),
			"hand_masses":[1.0/body.inv_mass[body.HAND_L],1.0/body.inv_mass[body.HAND_R]]}
		# Exercise ongoing dispatch once: a candidate must not return to the
		# production target helper after initialization. Do not demand equal
		# outcomes or a prescribed final pose from this synthetic single tick.
		fighter.aim=clampf(aim+.04,-.68,.58)
		fighter.guard=clampf(guard+.03,0.0,1.0)
		model._advance_body115(side,1.0/120.0)
		var next_pose:Dictionary=rider.previous_targets.pose
		observed.next_target_arms={}
		for anatomical in ["left","right"]:
			var normalized={"projection":next_pose[anatomical].projection}
			for key in ["shoulder","elbow","hand"]:
				normalized[key]=vector122((Transform2D(next_pose.torso_transform).affine_inverse()*Vector2(next_pose[anatomical][key]))*Vector2(facing,1))
			observed.next_target_arms[anatomical]=normalized
		observed.next_target_shoulder_left=vector122((Transform2D(next_pose.torso_transform).affine_inverse()*Vector2(next_pose.left.shoulder))*Vector2(facing,1))
		observed.next_target_shoulder_right=vector122((Transform2D(next_pose.torso_transform).affine_inverse()*Vector2(next_pose.right.shoulder))*Vector2(facing,1))
		for index in range(4):check122(body.bones[index][2]==initial_lengths[index],"Control target update recaptured physical bone length")
		# Small synthetic role impulses at the hand itself: check actual body
		# routing without creating or claiming a natural contact or win.
		for role in ["shield","lance"]:
			var selected=body.HAND_L if role=="shield" else body.HAND_R
			var other=body.HAND_R if role=="shield" else body.HAND_L
			var before_selected:Vector2=body.vel[selected]
			var before_other:Vector2=body.vel[other]
			body.apply_impulse115(role,body.p[selected],Vector2(10*facing,0))
			check122(body.vel[selected].distance_to(before_selected)>0.0 and body.vel[other].distance_to(before_other)<.000001,"Impulse routed to the wrong anatomical hand: "+role)
		observations.append(observed)
	var maximum_shoulder=0.0;var maximum_bone=0.0;var maximum_pose=0.0;var maximum_angle=0.0
	for anatomical in ["left","right"]:
		var a:Dictionary=observations[0].arms[anatomical]
		var b:Dictionary=observations[1].arms[anatomical]
		for key in ["shoulder","elbow","hand"]:
			var error=Vector2(a[key][0],a[key][1]).distance_to(Vector2(b[key][0],b[key][1]))
			maximum_pose=maxf(maximum_pose,error)
			if key=="shoulder":maximum_shoulder=maxf(maximum_shoulder,error)
		for index in range(2):
			maximum_bone=maxf(maximum_bone,absf(float(a.registered_lengths[index])-float(b.registered_lengths[index])))
			for key in ["captured","lo","hi"]:maximum_angle=maxf(maximum_angle,absf(float(a.joints[index][key])-float(b.joints[index][key])))
	maximum_angle=maxf(maximum_angle,absf(wrapf(float(observations[0].shield_rest_reference_facing)-float(observations[1].shield_rest_reference_facing),-PI,PI)))
	var next_shoulder_error=0.0;var next_pose_error=0.0
	for anatomical in ["left","right"]:
		for key in ["shoulder","elbow","hand"]:
			var a:Array=observations[0].next_target_arms[anatomical][key]
			var b:Array=observations[1].next_target_arms[anatomical][key]
			next_pose_error=maxf(next_pose_error,Vector2(a[0],a[1]).distance_to(Vector2(b[0],b[1])))
	for key in ["next_target_shoulder_left","next_target_shoulder_right"]:
		var a:Array=observations[0][key];var b:Array=observations[1][key]
		next_shoulder_error=maxf(next_shoulder_error,Vector2(a[0],a[1]).distance_to(Vector2(b[0],b[1])))
	var symmetric=maximum_shoulder<=POSITION_TOLERANCE122 and maximum_bone<=POSITION_TOLERANCE122 and maximum_pose<=POSITION_TOLERANCE122 and maximum_angle<=ANGLE_TOLERANCE122 and next_shoulder_error<=POSITION_TOLERANCE122 and next_pose_error<=POSITION_TOLERANCE122
	rows122.append({"kit":kit,"lean":lean,"aim":aim,"guard":guard,"speed":speed,"gait_phase":.7,"fighters":observations,
		"shoulder_mirror_error":maximum_shoulder,"bone_length_difference":maximum_bone,"target_pose_mirror_error":maximum_pose,
		"captured_angle_difference":maximum_angle,"next_target_shoulder_mirror_error":next_shoulder_error,"next_target_pose_mirror_error":next_pose_error,"symmetric":symmetric})

func finish122()->void:
	check122(rows122.size()==EXPECTED_PAIRS122 and completed122==EXPECTED_PAIRS122,"Required 54 paired fixtures were not all completed")
	var asymmetric=0
	for row in rows122:
		if not row.symmetric:asymmetric+=1
	var symmetry_passed=rows122.size()==EXPECTED_PAIRS122 and asymmetric==0
	if expectation122=="mirror":check122(symmetry_passed,"Facing changes physical arm registration; inspect per-pose errors")
	elif expectation122=="asymmetric":check122(asymmetric>0,"Diagnostic expected an observed asymmetry but none was recorded")
	var output=FileAccess.open(report_path122,FileAccess.WRITE)
	if output==null:push_error("ARM_GEOMETRY122 could not create report");quit(2);return
	var sources=[]
	for path in [solver_path122,"res://scripts/core/rider_rig115.gd","res://scripts/core/mounted_body115.gd","res://scripts/visual/rider_body114.gd"]:sources.append(source122(path))
	output.store_string(JSON.stringify({"passed":failures122.is_empty(),"symmetry_passed":symmetry_passed,"expectation":expectation122,
		"failures":failures122,"checks":checks122,"expected_pairs":EXPECTED_PAIRS122,"completed_pairs":completed122,"asymmetric_pairs":asymmetric,
		"position_tolerance":POSITION_TOLERANCE122,"angle_tolerance":ANGLE_TOLERANCE122,"sources":sources,"candidate_provenance":candidate_provenance122,"rows":rows122,
		"scope":"Synthetic paired engine fixtures with identical kit/controls/gait and translated lanes. Both actual selected model factories initialize and update their bodies. Registered/compiled lengths, target/captured joints, finite one-tick target dispatch and actual shield/lance hand impulse routing are checked. No forced match result, natural win rate, image, performance or human motion claim. In asymmetric/observe diagnostic modes passed does not mean symmetry passed.",
		"gpu_follow_up":["Both facings with low/middle/high guard, low/high lance and forward/back lean: shoulder/socket, elbow, glove and weapon connections.","Far/near arm occlusion and chest/helmet crossing; common projection=1 must not reintroduce belt-level elbows.","Actual hit overlay matches solved shield/lance anchors, finite recoil and same-body unseating transfer.","Grounded shield-arm support, torso propping, hidden elbow versus visible silhouette and final settling; no freeze or snap.","Normal-time motion review remains required; a numeric mirror pass does not select the final art pose."]},"\t"))
	output.close()
	print("ARM_GEOMETRY122 pairs=",completed122," asymmetric=",asymmetric," expectation=",expectation122," failures=",failures122)
	quit(0 if failures122.is_empty() else 1)
