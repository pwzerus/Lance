extends "res://tests/test_experience122_physical_fuzz.gd"
## Exact whole-fuzz case 53 plus bounded post-advance observer streaming.
## No changes to original seeds, controls, time step, ownership, stop or assertions.
const FALL_SELF122="res://tests/test_experience122_fall_force.gd"
const FALL_PARENT122="res://tests/test_experience122_physical_fuzz.gd"
const W_DIR122="E:/GALUMU/docs/development/logs/experience122-fall-observer/W/"
var fall_stream122:FileAccess
var fall_path122=""
var fall_frames122=0
var fall_records122=0
var fall_peak122=0
var fall_detail_peak122=0
var fall_dropped122=0
var fall_detail_dropped122=0
var fall_first122:Dictionary={}
var fall_last122:Dictionary={}
var fall_observation_proof122:Dictionary={}

func run()->void:
	var args:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		for key in ["solver","input","report","first","count","ids","folder"]:
			if argument.begins_with("--"+key+"="):
				if args.has(key):push_error("FALL_FORCE122 duplicate argument");quit(2);return
				args[key]=argument.trim_prefix("--"+key+"=")
	if str(args.get("solver",""))!=W_DIR122+"model_W.gd" or str(args.get("input",""))!=W_DIR122+"manifest_paths_fix.json" or str(args.get("ids",""))!="53" or int(args.get("first","-1"))!=53 or int(args.get("count","0"))!=1 or args.has("folder"):
		push_error("FALL_FORCE122 requires the registered W chain and only --first=53 --count=1 --ids=53; no GPU option in this observer");quit(2);return
	var report=str(args.get("report","")).replace("\\","/")
	if report.is_empty() or report!=report.simplify_path() or not report.begins_with("E:/GALUMU/docs/development/logs/phys115-experience122-"):
		push_error("FALL_FORCE122 requires a new local diagnostic report");quit(2);return
	fall_path122=report+".force.jsonl"
	if FileAccess.file_exists(fall_path122):push_error("FALL_FORCE122 refuses to overwrite trace");quit(2);return
	await super.run()

func verify_copy122()->bool:
	if not super.verify_copy122():return false
	var expected=function_source122(FALL_PARENT122,"run_selected122")
	var changes:Array=[
		["\t\t\t\tactor.advance(1.0/120.0)\n","\t\t\t\tactor.advance(1.0/120.0)\n\t\t\t\tstream_fall_step122(actor,id,tick,detach)\n"],
		["\tFileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({\"passed\":failures.is_empty(),","\tfinish_fall_trace122()\n\tFileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({\"passed\":failures.is_empty(),"]
	]
	for change in changes:
		if expected.count(str(change[0]))!=1:return false
		expected=expected.replace(str(change[0]),str(change[1]))
	var equal=expected==function_source122(FALL_SELF122,"run_selected122")
	proof122.fall_original_run_equal_after_observation_only_changes=equal
	proof122.fall_transforms=changes
	proof122.fall_driver_sha256=FileAccess.get_sha256(FALL_SELF122)
	return equal

func strip_observer122(source:String)->String:
	var lines=PackedStringArray();var inside=false;var begins=0;var ends=0
	for line in source.split("\n",true):
		var tag=line.strip_edges()
		if tag=="# OBS122_BEGIN":
			if inside:return ""
			inside=true;begins+=1;continue
		if tag=="# OBS122_END":
			if not inside:return ""
			inside=false;ends+=1;continue
		if not inside:lines.append(line)
	if inside or begins!=52 or ends!=52:return ""
	return "\n".join(lines)

func hash_source122(source:String)->String:
	var ctx=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(source.to_utf8_buffer())
	return ctx.finish().hex_encode()

func verify_candidate122()->bool:
	if not super.verify_candidate122():return false
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(selected_manifest122))
	var reference:Dictionary=manifest.get("observer_reference",{})
	var checked:Dictionary={}
	for path in reference.get("files",{}):
		if not safe122(str(path)):return false
		var hash=FileAccess.get_sha256(str(path))
		if hash!=str(reference.files[path]):return false
		checked[path]=hash
	var udir="E:/GALUMU/docs/development/logs/experience122-mirror-candidates/U/"
	for name in ["body_U.gd","mounted_U.gd","match_U.gd","manifest.json"]:
		if not checked.has(udir+name):return false
	var stripped=strip_observer122(FileAccess.get_file_as_string(selected_body122))
	if stripped.is_empty() or hash_source122(stripped)!=checked[udir+"body_U.gd"]:return false
	var mounted=FileAccess.get_file_as_string(selected_mounted122).replace(W_DIR122+"body_W.gd",udir+"body_U.gd")
	if hash_source122(mounted)!=checked[udir+"mounted_U.gd"]:return false
	var model=FileAccess.get_file_as_string(selected_model122).replace("MountedW122","MountedU122").replace(W_DIR122+"mounted_W.gd",udir+"mounted_U.gd")
	if hash_source122(model)!=checked[udir+"match_U.gd"]:return false
	fall_observation_proof122={"references":checked,"body_strip_byte_identical_U":true,"body_stripped_sha256":hash_source122(stripped),"mounted_reverse_byte_identical_U":true,"model_reverse_byte_identical_U":true,"marked_blocks":52,"no_physical_formula_changes":true}
	proof122.fall_observation_proof=fall_observation_proof122
	return true

func stream_fall_step122(actor:Variant,id:int,tick:int,detach:float)->void:
	var body=actor.body
	var records:Variant=body.get("observer_records122")
	if not records is Array:
		failures.append("FALL_FORCE122 observer fields absent");return
	fall_dropped122+=int(body.get("observer_dropped122"))
	fall_detail_dropped122+=int(body.get("observer_detail_dropped122"))
	if records.is_empty():return
	if fall_stream122==null:
		fall_stream122=FileAccess.open(fall_path122,FileAccess.WRITE)
		if fall_stream122==null:failures.append("FALL_FORCE122 cannot open trace");return
	fall_frames122+=1;fall_records122+=records.size();fall_peak122=maxi(fall_peak122,records.size())
	for record in records:fall_detail_peak122=maxi(fall_detail_peak122,record.details.size())
	var stamp={"id":id,"tick":tick,"model_time":(tick+1)/120.0,"detach_time":detach,
		"actor_age":actor.age,"body_age":body.age,"free_origin_body_age":float(body.get("observer_free_origin122")),
		"observed_fall_age":body.age-float(body.get("observer_free_origin122")),"h":float(body.get("observer_h122")),"dt":float(body.get("observer_dt122")),
		"dropped":int(body.get("observer_dropped122")),"detail_dropped":int(body.get("observer_detail_dropped122"))}
	if fall_first122.is_empty():fall_first122=stamp.duplicate(true)
	fall_last122=stamp.duplicate(true)
	stamp.records=records
	fall_stream122.store_line(JSON.stringify(stamp))

func finish_fall_trace122()->void:
	if fall_stream122!=null:fall_stream122.flush();fall_stream122.close()
	if fall_frames122==0:failures.append("FALL_FORCE122 no observations")
	if fall_dropped122!=0 or fall_detail_dropped122!=0:failures.append("FALL_FORCE122 observation bound exceeded")
	proof122.fall_force_trace={"file":fall_path122,"sha256":FileAccess.get_sha256(fall_path122) if FileAccess.file_exists(fall_path122) else "",
		"frames":fall_frames122,"records":fall_records122,"peak_records_per_step":fall_peak122,"peak_details_per_stage":fall_detail_peak122,
		"records_dropped":fall_dropped122,"details_dropped":fall_detail_dropped122,"first":fall_first122,"last":fall_last122,
		"windows_after_first_empty_support_body_step":[[.25,1.10],[5.0,5.25]],"record_bound":512,"detail_bound":128,
		"contact_scope":"State contact flags are original whole-step latched contacts. Detail floor operations are actual local corrections in the current sweep; no contact flag resets or extra contact solves.",
		"units":"Position multipliers: linear kg*px or angular kg*px^2. joint_velocity uses reconstructed velocity impulse. Position multipliers are NOT energy or impact momentum. State positions px, angles radians, rates per second.",
		"scope":"Only case53. Original U case and trace fields must compare exactly before causal interpretation. Observer allocation/serialization excludes performance claims; no rendered or human-play validation."}

func run_selected122() -> void:
	var path="";var first=0;var count=64;var selected=[];var folder=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--ids="):
			for number in arg.trim_prefix("--ids=").split(","):selected.append(int(number))
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg.begins_with("--first="):first=int(arg.trim_prefix("--first="))
		if arg.begins_with("--count="):count=clampi(int(arg.trim_prefix("--count=")),1,128)
	if path.is_empty() or FileAccess.file_exists(path) or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if not folder.is_empty():
		if DisplayServer.get_name()=="headless" or DirAccess.dir_exists_absolute(folder):quit(2);return
		DirAccess.make_dir_recursive_absolute(folder);root.size=Vector2i(1280,720);root.content_scale_size=root.size
		RenderingServer.set_default_clear_color(Color("21382f"))
	var items=Catalogue115.load_items();var rows=[];var releases=0
	for id in range(first,first+count):
		if not selected.is_empty() and id not in selected:continue
		var rng=RandomNumberGenerator.new();rng.seed=115400+id
		var level=Campaign115.level(items,1+(id*17)%80)
		var stats=Catalogue115.stats(items,level.equipment)
		var model=new_match122(stats,115400+id)
		var f:Dictionary=model.fighters[0];var facing=1 if id%2==0 else -1
		f.x=1000.0 if id%4<2 else -1000.0;f.lane_y=32.0 if facing>0 else -32.0;f.direction=facing
		f.speed=rng.randf_range(180,460);f.gait_moving=true;f.gait_phase=rng.randf_range(0,TAU)
		f.lean=rng.randf_range(-1,1);f.guard=rng.randf_range(0,1);f.aim=rng.randf_range(-.6,.5)
		var zone=["head","body","flank","shield"][id%4]
		var force=rng.randf_range(45,125)
		ensure_selected122(model,0)
		var stage=Node2D.new();root.add_child(stage)
		var rider=null
		if not folder.is_empty():
			rider=load("res://scripts/visual/rider_view.gd").new();rider.fighter=f;stage.add_child(rider);rider.set_process(false)
			stage.scale=Vector2.ONE*1.25;stage.position.y=600
			var floor_line=Line2D.new();floor_line.points=PackedVector2Array([Vector2(-10000,f.lane_y+12),Vector2(10000,f.lane_y+12)]);floor_line.width=1;floor_line.default_color=Color("ad9b65");stage.add_child(floor_line)
		var actor=null;var detach=-1.0;var settled_at=-1.0;var gap=0.0;var bone_error=0.0
		var impulse={};var transfer_error=0.0;var trace=[]
		for tick in range(900):
			if tick==144 and actor==null:
				var physical=model.bodies115[0]
				impulse={"zone":zone,"position":point_for(physical.body,zone,id%3==0),"direction":-facing,"impulse":force,"defender_speed":f.speed,"ko_reason":"impact"}
				physical.queue_hit(impulse)
				if id%3==0:f.unconscious=true;f.ko=true
			f.x+=float(f.speed)*facing/120.0
			f.gait_phase+=TAU*Model.Gait.frequency(float(f.speed))/120.0
			if actor==null:
				model._advance_body115(0,1.0/120.0)
				var physical=model.bodies115[0]
				if physical.detached:
					detach=(tick+1)/120.0;releases+=1
					if tick<144:failures.append("Calm rider lost support before impact: "+str(id))
					var same_body=physical.body;var old_points=same_body.p.duplicate();var old_velocity=same_body.vel.duplicate()
					var payload=model.take_body115(0)
					actor=Fallen.new();stage.add_child(actor);actor.setup(f,impulse,null,payload)
					actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
					if actor.body!=same_body:failures.append("Ownership changed body identity: "+str(id))
					for i in range(Body.COUNT):transfer_error=maxf(transfer_error,maxf(old_points[i].distance_to(actor.body.p[i]),old_velocity[i].distance_to(actor.body.vel[i])))
			else:
				actor.advance(1.0/120.0)
				stream_fall_step122(actor,id,tick,detach)
				if tick%30==0:
					var values={}
					for name in ["near_hip","far_hip","near_knee","far_knee","left_upper","right_upper","left_elbow","right_elbow"]:values[name]=actor.body.flex(name)
					trace.append({"age":actor.age,"angle":actor.rotation,"spine":actor.body.spine_flex(),"pelvis_angle":actor.body.pelvis_theta,"gap":actor.support_gap(),"flex":values,"chest_contact":actor.body.chest_contact115,"pelvis_contact":actor.body.pelvis_contact115,"rest":actor.body.rest,"points":Array(actor.body.p),"velocities":Array(actor.body.vel),"contacts":actor.body.contacts.keys(),"shield_omega":actor.body.shield_omega115,"shield_angle":actor.body.shield_theta115,"shield_mass":actor.body.shield_mass115,"shield_inertia":actor.body.shield_inertia115,"shield_com_delta":actor.body._extension_point(actor.body.extensions.shield,false,actor.body.shield_centre115)-actor.body.p[Body.HAND_L] if actor.body.extensions.has("shield") else Vector2.ZERO,"shield_strap":actor.body.wrap_angle(actor.body.shield_theta115-(actor.body.p[Body.HAND_L]-actor.body.p[Body.ELBOW_L]).angle()+float(actor.body.extensions.shield.angle0)) if actor.body.extensions.has("shield") else 0.0,"feet":actor.body.feet115.duplicate(true),"body_x":actor.body.x,"body_v":actor.body.v,"max_rest_travel":rest_travel117(actor.settle_samples114)})
				for bone in actor.body.bones:bone_error=maxf(bone_error,absf(actor.body.end_position(bone[0]).distance_to(actor.body.p[bone[1]])-float(bone[2])))
				if actor.settled:
					settled_at=actor.age;gap=actor.support_gap();break
				if actor.age>=6.0:gap=actor.support_gap();break
			if not folder.is_empty() and tick%30==0:
				rider.position=Vector2(f.x,f.lane_y);rider._process(1.0/120.0)
				stage.position.x=640-(actor.position.x if actor!=null else float(f.x))*1.25
				await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(folder+"/case%03d-t%03d.png"%[id,tick])
		var raised=actor._unsupported_leg115() if actor!=null else false
		if transfer_error>.001:failures.append("Transfer position/velocity jump: "+str(id))
		if actor!=null and (settled_at<0 or settled_at>4.0+.00001):failures.append("Four-second shared-body rest: "+str(id))
		if raised or (actor!=null and gap>14):failures.append("Unsupported shared-body pose: "+str(id))
		rows.append({"id":id,"level":level.number,"zone":zone,"force":force,"facing":facing,"equipment":level.equipment,"detach_time":detach,"settled_at":settled_at,"final_gap":gap,"unsupported_leg":raised,"transfer_error":transfer_error,"raw_bone_error":bone_error,"unconscious":f.unconscious,"trace":trace})
		var profiled_body=actor.body if actor!=null else model.bodies115[0].body
		if profiled_body.has_method("profile117"):rows[-1]["profile117"]=profiled_body.profile117()
		stage.free()
		if (id-first)%8==7:FileAccess.open(path+".partial",FileAccess.WRITE).store_string(JSON.stringify({"cases":rows,"failures":failures},"\t"))
	if releases==0:failures.append("Fixture produced no actual releases")
	finish_fall_trace122()
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"cases":rows,"releases":releases,"candidate122":proof122,"scope":"Protected deterministic mounted-body impulse fixtures with campaign gear/lean/aim/guard/stride phase and alternating consciousness; no HP damage or manual launch/forced rest, no rendered or human acceptance."},"\t"))
	quit(0 if failures.is_empty() else 1)
