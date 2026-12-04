extends "res://scripts/visual/rider_body114.gd"
var contact_events123:Array=[]
var normal_only123=false
var material123:Dictionary={}
var normal123:Dictionary={}

func contact_state123()->Dictionary:
	var feet:Dictionary={}
	for key in feet115:feet[key]=[feet115[key].angle,feet115[key].get("ground_roll117",0.0)]
	return {"x":x,"theta":theta,"pelvis_x":pelvis_x,"pelvis_theta":pelvis_theta,"p":p.duplicate(),"shield_theta":shield_theta115,"feet":feet,"shield_roll_loss":shield_ground_roll117,"contacts":contacts.duplicate(true),"feedback":ground_feedback117.duplicate(true),"touching":touching.duplicate(),"core":core_contact}

func material_point123(data:Dictionary,locator:Dictionary,previous:bool=false)->Vector2:
	if not bool(locator.skin):return _extension_point(data,previous,locator.offset)
	var ids:Vector3i=locator.ids;var weights:Vector3=locator.weights
	var finish:Vector2=prev[data.b] if previous else p[data.b]
	var start:Vector2=prev[data.a] if previous else p[data.a]
	var angle:float=(finish-start).angle()-float(data.angle0)
	var foot:Dictionary=feet115[data.foot115]
	var foot_angle:float=float(foot.previous if previous else foot.angle)
	var blend:float=wrap_angle(foot_angle-angle)
	var point:Vector2=finish
	for index in range(3):
		if weights[index]==0.0:continue
		var vertex:int=ids[index]
		point+=Vector2(data.skin_offsets115[vertex]).rotated(angle+blend*float(data.skin_weights115[vertex]))*weights[index]
	return point

func locate_material123(data:Dictionary,point:Vector2)->Dictionary:
	var best:Dictionary={};var error:float=INF
	if data.has("skin_offsets115"):
		for sample in data.skin_samples115:
			var locator={"skin":true,"ids":sample[0],"weights":sample[1]}
			var distance:float=material_point123(data,locator).distance_to(point)
			if distance<error:error=distance;best=locator
	else:
		for offset in data.offsets:
			var locator={"skin":false,"offset":offset}
			var distance:float=material_point123(data,locator).distance_to(point)
			if distance<error:error=distance;best=locator
	best.source_error=error
	return best

func numeric_foot_lever123(data:Dictionary,locator:Dictionary)->Vector2:
	if not data.has("foot115"):return Vector2.ZERO
	var foot:Dictionary=feet115[data.foot115]
	var original:float=float(foot.angle)
	# Float32 points require a resolved central-difference displacement.
	var epsilon:float=.002
	foot.angle=original+epsilon;var plus:Vector2=material_point123(data,locator)
	foot.angle=original-epsilon;var minus:Vector2=material_point123(data,locator)
	foot.angle=original
	var derivative:Vector2=(plus-minus)/(2.0*epsilon)
	return Vector2(derivative.y,-derivative.x)

func position_impulse123(before:Dictionary,after:Dictionary)->Vector2:
	var result:Vector2=(Vector2(after.x)-Vector2(before.x))*mass
	for index in range(p.size()):result+=(Vector2(after.p[index])-Vector2(before.p[index]))/inv_mass[index]
	return result

func _push_extension115(data:Dictionary,point:Vector2,axis:Vector2,distance:float,limit:float=INF,foot_weight:float=0.0,skin_foot_lever:Vector2=Vector2(INF,INF))->float:
	if axis==Vector2.UP:
		material123=locate_material123(data,point)
		var before:Dictionary=contact_state123()
		var old_point:Vector2=material_point123(data,material123,true)
		var multiplier:float=super._push_extension115(data,point,axis,distance,limit,foot_weight,skin_foot_lever)
		normal123={"material":material123.duplicate(true),"point_before":point,"old_point":old_point,"state_before":before,"state_after":contact_state123(),"point_after":material_point123(data,material123),"multiplier":multiplier}
		return multiplier
	var before:Dictionary=contact_state123()
	var actual:Vector2=material_point123(data,material123)
	var numerical:Vector2=numeric_foot_lever123(data,material123)
	var multiplier:float=0.0
	if not normal_only123:multiplier=super._push_extension115(data,point,axis,distance,limit,foot_weight,skin_foot_lever)
	var after:Dictionary=contact_state123()
	contact_events123.append({"normal":normal123.duplicate(true),"supplied_point":point,"actual_point":actual,"actual_travel":actual.x-Vector2(normal123.old_point).x,"supplied_foot_lever":skin_foot_lever,"numeric_foot_lever":numerical,"distance":distance,"limit":limit,"returned_multiplier":multiplier,"signed_multiplier":signf(distance)*multiplier,"position_impulse":position_impulse123(before,after),"state_before":before,"state_after":after,"actual_point_after":material_point123(data,material123)})
	return multiplier

var feedback_calls123:Array=[]

func _ground_feedback117(part:String,point:Vector2,before:Vector2,effective_mass:float)->void:
	feedback_calls123.append({"part":part,"point":point,"before":before,"mass":effective_mass})
	super._ground_feedback117(part,point,before,effective_mass)
