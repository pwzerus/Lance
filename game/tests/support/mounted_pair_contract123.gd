extends RefCounted
## Portable production contract. The MP2 numerical whitelist is unchanged;
## unknown fields and all actual command/gameplay semantics remain strict.
const Model=preload("res://scripts/core/joust_match.gd")
const SCHEDULER_FIELDS123=["pair_dispatches123","pair_waits123","pair_completed123","pair_fallbacks123","pair_trace_fallbacks123","pair_cache_fallbacks123","pair_wait_errors123","pair_active_task123"]
const COMMAND_FIELDS123=["mp2_command_arguments","mp2_command_counts"]

class ObservedModel:
	extends "res://scripts/core/joust_match.gd"
	## Observe actual arguments; do not generate or share either model's commands.
	var mp2_command_arguments:Array=[[],[]]
	var mp2_command_counts:Array=[0,0]
	func set_controls(index:int,aim:float,lean:float,boost:bool,delta:float,guard:float=-1.0)->void:
		mp2_command_arguments[index]=[index,aim,lean,boost,delta,guard]
		mp2_command_counts[index]+=1
		super.set_controls(index,aim,lean,boost,delta,guard)

class SerialModel:
	extends ObservedModel
	## Same current production step, only the pair scheduling point is serial.
	## Defining this method is valid before production adds its matching hook.
	func _advance_pair123(delta:float)->bool:
		for index in range(fighters.size()):_advance_body115(index,delta)
		return true

const MP2_LIMITS={"position":.01,"angle":.00001,"velocity":.01,"angular_velocity":.0001,"basis":.000001,"energy_ratio":.000001}
const MP2_BODY_POSITION=["x","x_prev","pelvis_x","pelvis_prev","p","prev","skin_vertices216","last_x","trunk_drift"]
const MP2_BODY_VELOCITY=["v","pelvis_v","vel","trunk_speed"]
const MP2_BODY_ANGLE=["theta","theta_prev","pelvis_theta","pelvis_theta_prev","shield_theta115","shield_previous115","shield_strap_previous115","shield_roll","last_theta","guide_angle","trunk_turn"]
const MP2_BODY_RATE=["omega","pelvis_omega","shield_omega115","trunk_spin"]
const MP2_MOUNTED_ANGLE=["shaft_aim","wrist_compensation120","clearance_target122","clearance_projection_aim122"]
const MP2_MOUNTED_GEOMETRY=["snapshot","previous_snapshot","current_snapshot","previous_targets","simulated_targets"]
const MP2_POINT_KEYS=["position","point","origin","head","hand","shoulder","elbow","hip","knee","ankle","bar","stirrup","seat_offset","saddle","saddle_previous","centre","center","boot","boot_outline","helmet","body","flank","shield","head_hinge","tip","break_tip","break_hand","prev_head","prev_body","prev_shield","prev_hand","prev_tip","prev_flank"]
const MP2_ANGLE_KEYS=["angle","rotation","lean","aim","lance_aim","lance_projection_aim122","shield_angle","head_angle","gait_pitch","pitch","head_rotation","pelvis_angle","spine","neck","left_upper","left_elbow","right_upper","right_elbow","near_hip","near_knee","far_hip","far_knee","shield_relative","target115","break_angle","combat_elevation"]
const MP2_EVENT_POINTS=["position","point","break_tip","break_hand","contact_point","hit_position","target_position"]
const MP2_OBSERVATION_POINTS=["head","body","shield","tip","own_body","flank","gap"]
var mp_model_fields123:Array=[]
var mp_field_cache123:Dictionary={}
var mp_difference_detail123:Dictionary={}
var mp_trace_fallback123=false
var mp2_summary:Dictionary={}
var mp2_tick=0
var mp2_tail=false
var mp2_strict_count=0
var mp2_bound_count=0
var mp2_differences=0
var mp2_first_strict:Dictionary={}
var mp2_first_difference:Dictionary={}
var mp2_examples:Array=[]

func configure123(plain:Object,trace_fallback:bool)->Array:
	mp_trace_fallback123=trace_fallback
	mp_model_fields123=object_fields123(plain).duplicate()
	for field in SCHEDULER_FIELDS123:mp_model_fields123.erase(field)
	return mp_model_fields123

func scheduling123(candidate:Object)->Dictionary:
	return {"dispatches":candidate.get("pair_dispatches123"),"waits":candidate.get("pair_waits123"),"worker_completed":candidate.get("pair_completed123"),
		"fallbacks":candidate.get("pair_fallbacks123"),"trace_fallbacks":candidate.get("pair_trace_fallbacks123"),"cache_fallbacks":candidate.get("pair_cache_fallbacks123"),
		"wait_errors":candidate.get("pair_wait_errors123"),"active_task":candidate.get("pair_active_task123")}

func scheduler_valid123(candidate:Object)->bool:
	var row=scheduling123(candidate)
	return int(row.active_task)==-1 and int(row.dispatches)==int(row.waits) and int(row.dispatches)==int(row.worker_completed) and int(row.wait_errors)==0 and (not mp_trace_fallback123 or int(row.dispatches)==0)

func model_difference123(old:Object,candidate:Object)->String:
	for key in mp_model_fields123:
		var difference=difference_mp123(old.get(key),candidate.get(key),"model."+str(key))
		if not difference.is_empty():return difference
	if not scheduler_valid123(candidate):return "candidate.unjoined_or_failed_job"
	return ""

func object_fields123(value: Object) -> Array:
	var source=value.get_script()
	if source!=null and mp_field_cache123.has(source):return mp_field_cache123[source]
	var fields=[]
	for property in value.get_property_list():
		if int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:fields.append(str(property.name))
	if source!=null:mp_field_cache123[source]=fields
	return fields


func difference_mp123(a: Variant, b: Variant, path: String, depth: int=0) -> String:
	if depth>40:return path+".depth_limit"
	if typeof(a)!=typeof(b):return path+".type"
	if a is Array:
		if a.size()!=b.size():return path+".size"
		for index in range(a.size()):
			var difference=difference_mp123(a[index],b[index],path+"["+str(index)+"]",depth+1)
			if not difference.is_empty():return difference
		return ""
	if a is Dictionary:
		if a.keys()!=b.keys():return path+".keys_or_order"
		for key in a:
			var difference=difference_mp123(a[key],b[key],path+"."+str(key),depth+1)
			if not difference.is_empty():return difference
		return ""
	if a is Object:
		if a==null or b==null:return "" if a==b else path+".null"
		if a is RandomNumberGenerator:
			return "" if b is RandomNumberGenerator and a.seed==b.seed and a.state==b.state else path+".rng"
		if a.get_script()!=b.get_script():return path+".script"
		var fields=object_fields123(a)
		if fields!=object_fields123(b):return path+".fields"
		if fields.is_empty():return "" if a==b else path+".opaque_object"
		for key in fields:
			var difference=difference_mp123(a.get(key),b.get(key),path+"."+str(key),depth+1)
			if not difference.is_empty():return difference
		return ""
	if a==b:return ""
	if mp_difference_detail123.is_empty():
		mp_difference_detail123={"path":path,"type":type_string(typeof(a)),"reference":str(a).substr(0,220),"candidate":str(b).substr(0,220)}
		if a is float and is_finite(a) and is_finite(b):
			mp_difference_detail123.reference_17="%.17f"%a
			mp_difference_detail123.candidate_17="%.17f"%b
			mp_difference_detail123.absolute_difference=absf(a-b)
		elif a is Vector2:mp_difference_detail123.distance=a.distance_to(b)
	return path+".value"


func reset_mp2()->void:
	mp2_summary.clear();mp2_strict_count=0;mp2_bound_count=0;mp2_differences=0
	mp2_first_strict.clear();mp2_first_difference.clear();mp2_examples.clear();mp2_tail=false;mp2_tick=0
	for category in MP2_LIMITS:mp2_summary[category]={"maximum":0.0,"limit":MP2_LIMITS[category],"path":"","tick":0,"terminal":false}


func note_mp2(path:String,a:Variant,b:Variant,category:String,error:float)->void:
	if error==0.0:return
	mp2_differences+=1
	var item={"path":path,"tick":mp2_tick,"terminal":mp2_tail,"category":category,"reference":str(a).substr(0,160),"candidate":str(b).substr(0,160),"error":error if is_finite(error) else "nonfinite"}
	if mp2_first_difference.is_empty():mp2_first_difference=item.duplicate(true)
	if category=="strict":
		mp2_strict_count+=1
		if mp2_first_strict.is_empty():mp2_first_strict=item.duplicate(true)
	else:
		var row:Dictionary=mp2_summary[category]
		if not row.maximum is String and (not is_finite(error) or error>float(row.maximum)):row.merge({"maximum":error if is_finite(error) else "nonfinite","path":path,"tick":mp2_tick,"terminal":mp2_tail},true)
		if not is_finite(error) or error>float(MP2_LIMITS[category]):mp2_bound_count+=1
	if (category=="strict" or not is_finite(error) or error>float(MP2_LIMITS[category])) and mp2_examples.size()<16:mp2_examples.append(item)


func numeric_category_mp2(scope:String,field:String,key:String,path:String,type:int)->String:
	if scope=="body":
		if field in MP2_BODY_POSITION:return "position"
		if field in MP2_BODY_VELOCITY:return "velocity"
		if field in MP2_BODY_ANGLE:return "angle"
		if field in MP2_BODY_RATE:return "angular_velocity"
		if field=="feet115":
			if key in ["angle","previous","relative_previous"]:return "angle"
			if key=="omega":return "angular_velocity"
		if field=="targets" and key in MP2_ANGLE_KEYS:return "angle"
		if field=="fast_joints115" and key=="target115":return "angle"
		if field=="extensions" and path.contains(".previous_skin_points116."):return "position"
	if scope=="mounted":
		if field in MP2_MOUNTED_ANGLE:return "angle"
		if field=="clearance_velocity122":return "angular_velocity"
		if field in MP2_MOUNTED_GEOMETRY:
			if key in MP2_ANGLE_KEYS:return "angle"
			if type==TYPE_TRANSFORM2D:return "transform"
			if key in MP2_POINT_KEYS:return "position"
		if field=="last_support" and key in ["saddle","saddle_previous","rein_anchor","rein_previous","stirrup_n","stirrup_f"]:return "position"
	if scope=="fighter":
		if field in ["prev_head","prev_body","prev_shield","prev_hand","prev_tip","prev_flank"]:return "position"
		if field in ["aim","prev_aim","prev_shield_angle"]:return "angle"
		if field in ["aim_rate","aim_velocity"]:return "angular_velocity"
		if field=="_body_pose115":
			if key in MP2_ANGLE_KEYS:return "angle"
			if type==TYPE_TRANSFORM2D:return "transform"
			if key in MP2_POINT_KEYS:return "position"
	if scope=="event":
		if key in MP2_EVENT_POINTS and type==TYPE_VECTOR2:return "position"
		if key in ["break_angle","combat_elevation"]:return "angle"
	if scope=="controller" and field=="history" and key in MP2_OBSERVATION_POINTS:return "position"
	if scope=="controller" and field=="commands" and key=="gap":return "position"
	return "strict"


func compare_mp2(a:Variant,b:Variant,path:String,scope:String="",field:String="",key:String="",depth:int=0)->void:
	if depth>40 or typeof(a)!=typeof(b):note_mp2(path,a,b,"strict",INF);return
	if a is Object:
		if a==null or b==null:
			if a!=b:note_mp2(path,a,b,"strict",INF)
			return
		if a is RandomNumberGenerator:
			if not b is RandomNumberGenerator or a.seed!=b.seed or a.state!=b.state:note_mp2(path+".rng",[a.seed,a.state],[b.seed,b.state],"strict",INF)
			return
		if a.get_script()!=b.get_script():note_mp2(path+".script",a.get_script(),b.get_script(),"strict",INF);return
		var next_scope=scope
		if a.get_script()==Model.Mounted115:next_scope="mounted"
		elif a.get_script()==Model.Mounted115.Body:next_scope="body"
		var fields=object_fields123(a)
		if fields!=object_fields123(b):note_mp2(path+".fields",fields,object_fields123(b),"strict",INF);return
		if fields.is_empty():
			if a!=b:note_mp2(path,a,b,"strict",INF)
			return
		for name in fields:compare_mp2(a.get(name),b.get(name),path+"."+name,next_scope,name if next_scope!=scope or field.is_empty() else field,name,depth+1)
		return
	if a is Dictionary:
		if a.keys()!=b.keys():note_mp2(path+".keys",a.keys(),b.keys(),"strict",INF);return
		for name in a:compare_mp2(a[name],b[name],path+"."+str(name),scope,str(name) if field.is_empty() else field,str(name),depth+1)
		return
	if a is Array or a is PackedVector2Array or a is PackedFloat32Array or a is PackedFloat64Array or a is PackedVector3Array:
		if a.size()!=b.size():note_mp2(path+".size",a.size(),b.size(),"strict",INF);return
		for index in range(a.size()):compare_mp2(a[index],b[index],path+"["+str(index)+"]",scope,field,key,depth+1)
		return
	if a==b:return
	var category=numeric_category_mp2(scope,field,key,path,typeof(a))
	if a is float:
		note_mp2(path,a,b,category,absf(a-b) if is_finite(a) and is_finite(b) else INF);return
	if a is Vector2:
		note_mp2(path,a,b,category,a.distance_to(b) if a.is_finite() and b.is_finite() else INF);return
	if a is Transform2D and category=="transform":
		note_mp2(path+".origin",a.origin,b.origin,"position",a.origin.distance_to(b.origin))
		note_mp2(path+".basis_x",a.x,b.x,"basis",a.x.distance_to(b.x));note_mp2(path+".basis_y",a.y,b.y,"basis",a.y.distance_to(b.y))
		note_mp2(path+".rotation",a.get_rotation(),b.get_rotation(),"angle",absf(a.get_rotation()-b.get_rotation()));return
	note_mp2(path,a,b,"strict",INF)


func energy_mp2(body)->float:
	var energy=.5*float(body.mass)*speed_squared_mp2(body.v)+.5*float(body.inertia)*float(body.omega)*float(body.omega)
	energy+=.5*float(body.pelvis_mass)*speed_squared_mp2(body.pelvis_v)+.5*float(body.pelvis_inertia)*float(body.pelvis_omega)*float(body.pelvis_omega)
	for index in range(body.vel.size()):
		if float(body.inv_mass[index])<=0.0:return INF
		energy+=.5/float(body.inv_mass[index])*speed_squared_mp2(body.vel[index])
	energy+=.5*float(body.shield_inertia115)*float(body.shield_omega115)*float(body.shield_omega115)
	for foot in body.feet115:
		var value:Dictionary=body.feet115[foot];energy+=.5*float(value.inertia)*float(value.omega)*float(value.omega)
	return energy


func speed_squared_mp2(velocity:Vector2)->float:
	return float(velocity.x)*float(velocity.x)+float(velocity.y)*float(velocity.y)


func visible_points_mp2(value:Dictionary)->Dictionary:
	return {"head":Model.head_position(value),"body":Model.body_position(value),"hand":Model.hand_position(value),"shield":Model.shield_position(value),"tip":Model.tip_position(value),"flank":Model.flank_position(value)}


func physical_metrics_mp2(models:Array)->void:
	for side in range(2):
		var path="observable["+str(side)+"]"
		var a=models[0].fighters[side];var b=models[1].fighters[side]
		var points_a=visible_points_mp2(a);var points_b=visible_points_mp2(b)
		for method in points_a:
			var pa:Vector2=points_a[method];var pb:Vector2=points_b[method]
			note_mp2(path+"."+method,pa,pb,"position",pa.distance_to(pb) if pa.is_finite() and pb.is_finite() else INF)
		var wa=models[0].bodies115[side];var wb=models[1].bodies115[side]
		if wa==null or wb==null or wa.body==null or wb.body==null:continue
		var ba=wa.body;var bb=wb.body
		var ea=energy_mp2(ba);var eb=energy_mp2(bb)
		var ratio=absf(ea-eb)/maxf(1.0,maxf(absf(ea),absf(eb))) if is_finite(ea) and is_finite(eb) else INF
		note_mp2(path+".kinetic_energy",ea,eb,"energy_ratio",ratio)
		for index in range(ba.joints.size()):
			var aa=ba._flex(ba.joints[index]);var ab=bb._flex(bb.joints[index]);note_mp2(path+".joint["+str(index)+"]",aa,ab,"angle",absf(aa-ab) if is_finite(aa) and is_finite(ab) else INF)
		var sa=ba.spine_flex();var sb=bb.spine_flex();note_mp2(path+".spine",sa,sb,"angle",absf(sa-sb) if is_finite(sa) and is_finite(sb) else INF)


func compare_models_mp2(models:Array)->void:
	for field in mp_model_fields123:
		if field=="fighters":
			for side in range(2):compare_mp2(models[0].fighters[side],models[1].fighters[side],"model.fighters["+str(side)+"]","fighter")
		elif field=="events":compare_mp2(models[0].events,models[1].events,"model.events","event")
		else:compare_mp2(models[0].get(field),models[1].get(field),"model."+field)
	var candidate=models[1]
	if not scheduler_valid123(candidate):note_mp2("scheduler.unjoined",scheduling123(candidate),{},"strict",INF)
	physical_metrics_mp2(models)


func event_summary_mp2(event:Dictionary)->Dictionary:
	var out:Dictionary={}
	for key in ["type","zone","attacker","defender","glanced","shield_region","damage","impulse","broke","shield_broke","dead","ko","unseated","ko_reason","points","pass","result"]:
		if event.has(key):out[key]=event[key]
	return out


