extends "res://tests/test_counterplay122.gd"
## A bounded, read-only close-pass recorder. No controller/physics changes.
const TRACE_LIMIT122 = 384
const TRACE_GAP122 = 900.0
var close_trace122: Array = []
var previous_kinematics122: Array = []
var trace_started122 = false
var trace_dropped122 = 0

func simulate(stats: Dictionary, seed_value: int, side: int, swapped: bool, policy: String, target: String) -> Dictionary:
	close_trace122=[]; previous_kinematics122=[]; trace_started122=false; trace_dropped122=0
	var row = super.simulate(stats,seed_value,side,swapped,policy,target)
	row.close_trace={"source_sha256":FileAccess.get_sha256("res://tests/test_counterplay_trace122.gd"),
		"frames":close_trace122,"dropped_frames":trace_dropped122,"limit":TRACE_LIMIT122,"start_gap":TRACE_GAP122,
		"scope":"Post-step 120Hz state from the unchanged production match. Trace starts when gap<=900. Original hit events remain authoritative, including first-contact geometry. No extra control calls, injury, force, state rewinds or RNG draws.",
		"replay_scope":"Pure production swept_lance/Shield.sweep on consecutive post-step snapshots for non-hit, still-eligible attackers whose own shaft and target shield did not fracture. Steps with a natural own hit use the original event rather than reconstructing a changed fracture/clearance endpoint. Terminal or acted snapshots do not create attacks.",
		"force_scope":"pending.impulse is the ORIGINAL full vector impulse, already multiplied by IMPULSE_SCALE; pending.remaining is undelivered duration in seconds. Remaining vector impulse is impulse*remaining/CONTACT_TIME (.045s). Never sum the repeated original vector across frames. last_hit is attribution only; scalar impulse is not energy."}
	return row

func collect_events(model: JoustMatch, side: int, elapsed: float, events: Array, first_contacts: Dictionary) -> void:
	var event_start = events.size()
	super.collect_events(model,side,elapsed,events,first_contacts)
	var emitted_indices: Array = []
	for index in range(event_start,events.size()): emitted_indices.append(index)
	var current: Array = []
	for index in range(2): current.append(kinematics122(model,index))
	var gap = absf(float(model.fighters[0].x)-float(model.fighters[1].x))
	if model.phase=="charge" and gap<=TRACE_GAP122: trace_started122=true
	if trace_started122:
		if close_trace122.size()<TRACE_LIMIT122:
			var replay: Array = []
			if previous_kinematics122.size()==2:
				for index in range(2): replay.append(replay_candidates122(index,previous_kinematics122,current,model.phase,events,emitted_indices))
			close_trace122.append({"time":elapsed,"model_time":model.time_elapsed,"phase":model.phase,
				"pass":model.pass_number,"gap":gap,"event_indices":emitted_indices,"fighters":current,"read_only_candidates":replay})
		else: trace_dropped122+=1
	previous_kinematics122=current

func kinematics122(model: JoustMatch, index: int) -> Dictionary:
	var f: Dictionary = model.fighters[index]
	var pose: Dictionary = f.get("_body_pose115",{})
	var frame: Transform2D = Model.shield_transform(f)
	var result = {"index":index,"x":float(f.x),"direction":int(f.direction),"lane_y":float(f.get("lane_y",0.0)),
		"head":Model.head_position(f),"body":Model.body_position(f),"flank":Model.flank_position(f),
		"hand":Model.hand_position(f),"tip":Model.tip_position(f),"command_aim":float(f.aim),
		"shaft_aim":Model.lance_angle(f),"render_angle":Model.lance_render_angle(f),"render_length":Model.lance_render_length(f),
		"projection_aim":float(pose.get("lance_projection_aim122",f.aim)),
		"shield_center":Model.shield_position(f),"shield_angle":Model.shield_angle(f),"shield_transform":frame,
		"shield_basis_x":frame.x,"shield_basis_y":frame.y,
		"shield_polygon":Model.Shield.world_polygon(Model.shield_position(f),Model.shield_angle(f),int(f.direction),str(f.stats.get("shield_shape","kite")),float(f.stats.get("shield_scale",1.0))) if float(f.shield)>0 else PackedVector2Array(),
		"shield_shape":str(f.stats.get("shield_shape","kite")),"shield_scale":float(f.stats.get("shield_scale",1.0)),
		"shield":float(f.shield),"acted":bool(f.acted),"broken":bool(f.broken),"ko":bool(f.ko),"dead":bool(f.dead),
		"guard":float(f.guard),"lean":float(f.lean),"arm":float(f.get("arm",100.0)),"hp":float(f.hp),
		"support":float(f.get("seat_support",1.0)),"unseated":bool(f.get("unseated",false))}
	var mounted = model.bodies115[index]
	if mounted!=null and mounted.body!=null:
		var body = mounted.body
		var physical = {"theta":body.theta,"pelvis_theta":body.pelvis_theta,"pelvis":body.pelvis_x,
			"left_shoulder":body.anchor("shoulder_l"),"left_elbow":body.p[body.ELBOW_L],"left_hand":body.p[body.HAND_L],
			"right_shoulder":body.anchor("shoulder_r"),"right_elbow":body.p[body.ELBOW_R],"right_hand":body.p[body.HAND_R],
			"seat_offset":pose.get("seat_offset",Vector2.ZERO),"support_contacts":body.support_contacts115.duplicate(true),
			"unsupported_time":mounted.unsupported_time,"impact_age":mounted.impact_age,"detached":mounted.detached,
			"shaft_aim":mounted.shaft_aim,"wrist_compensation":mounted.wrist_compensation120,
			"lance_clearance":mounted.lance_clearance122,"pending":mounted.pending.duplicate(true),
			"last_hit_zone":mounted.last_hit.get("zone",""),"last_hit_source":mounted.last_hit.get("source","contact"),
			"shield_roll":body.shield_roll}
		if mounted.last_support.has("saddle"):
			physical.saddle=mounted.last_support.saddle
			physical.pelvis_minus_saddle=body.pelvis_x-Vector2(mounted.last_support.saddle)
		result.physical=physical
	return result

func replay_candidates122(index: int, prior: Array, current: Array, phase: String, events: Array, emitted: Array) -> Dictionary:
	var old: Dictionary = prior[index]; var now: Dictionary = current[index]
	var target_old: Dictionary = prior[1-index]; var target_now: Dictionary = current[1-index]
	var result = {"attacker":index,"executed":false,"candidates":{},"skip_reason":""}
	if phase!="charge": result.skip_reason="not_charge"; return result
	for event_index in emitted:
		var event: Dictionary = events[event_index]
		if event.get("type","")=="hit" and int(event.attacker)==index:
			result.skip_reason="natural_hit_event_is_authoritative"; result.natural_event_index=event_index; return result
	if bool(old.acted) or bool(now.acted): result.skip_reason="acted_or_detached"; return result
	if bool(old.broken)!=bool(now.broken) or (float(target_old.shield)>0)!=(float(target_now.shield)>0):
		result.skip_reason="fracture_changed_endpoint"; return result
	if (float(target_now.x)-float(now.x))*int(now.direction)<-115.0:
		result.skip_reason="past_forward_hit_gate"; return result
	result.executed=true
	var earliest = 2.0
	for zone in ["head","body","flank","shield"]:
		if zone=="shield" and float(target_now.shield)<=0: continue
		var radius = {"head":24.0,"body":30.0,"flank":22.0,"shield":60.0*float(target_now.shield_scale)}[zone]
		var target_key = "shield_center" if zone=="shield" else zone
		var candidate: Dictionary = Model.swept_lance(old.hand,now.hand,float(old.render_angle),float(now.render_angle),
			float(old.render_length),float(now.render_length),int(now.direction),target_old[target_key],target_now[target_key],radius,DT)
		if zone=="shield" and not candidate.is_empty():
			candidate=Model.Shield.sweep(old.hand,now.hand,float(old.render_angle),float(now.render_angle),
				float(old.render_length),float(now.render_length),int(now.direction),target_old.shield_center,target_now.shield_center,
				float(target_old.shield_angle),float(target_now.shield_angle),int(target_now.direction),str(target_now.shield_shape),DT,float(target_now.shield_scale))
		result.candidates[zone]=candidate
		if not candidate.is_empty() and float(candidate.fraction)<earliest:
			earliest=float(candidate.fraction); result.earliest_zone=zone; result.earliest_fraction=earliest
	return result
