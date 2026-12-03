extends "res://tests/test_experience122_support_trace.gd"
## Sparse value captures from the unchanged natural simulation. No extra step.
const CAPTURE_TIMES122 = [2.7,2.85,3.1,4.75,5.0,6.9,7.0333,7.1333,7.3333,7.5]
const CAPTURE_VIEW_SOURCES122 = ["res://scripts/visual/rider_view.gd","res://scripts/visual/horse_art.gd","res://scripts/visual/horse_gait.gd","res://scripts/visual/horse_skin.gd","res://scripts/core/rider_rig115.gd","res://scripts/visual/head_fit.gd","res://scripts/visual/rider_arm_art.gd","res://scripts/visual/character_face.gd","res://scripts/visual/equipment_art.gd","res://scripts/visual/shield_art.gd","res://scripts/visual/lance_art.gd","res://scripts/core/joust_match.gd"]
var capture_records122: Array = []
var capture_next122 = 0
var capture_sources122: Dictionary = {}

func value_only122(value: Variant, depth: int = 0) -> bool:
	if depth>40:return false
	if typeof(value) in [TYPE_OBJECT,TYPE_CALLABLE,TYPE_SIGNAL,TYPE_RID]:return false
	if value is Dictionary:
		if value.size()>4096:return false
		for key in value:
			if not value_only122(key,depth+1) or not value_only122(value[key],depth+1):return false
	elif value is Array:
		if value.size()>4096:return false
		for item in value:
			if not value_only122(item,depth+1):return false
	return true

func collect_events(model: JoustMatch, side: int, elapsed: float, events: Array, first_contacts: Dictionary) -> void:
	super.collect_events(model,side,elapsed,events,first_contacts)
	if int(support_row_meta122.get("side",-1))!=0 or not bool(support_row_meta122.get("phase_swapped",false)):return
	if capture_next122>=CAPTURE_TIMES122.size():return
	if elapsed+.000001<float(CAPTURE_TIMES122[capture_next122]):return
	var requested = float(CAPTURE_TIMES122[capture_next122])
	var number = capture_next122+1
	capture_next122+=1
	check(elapsed-requested<=DT+.000001,"Natural capture missed its requested step")
	var destination = report_path.get_basename()+"-capture-%02d.bin" % number
	check(not FileAccess.file_exists(destination),"Preserve existing natural capture")
	if FileAccess.file_exists(destination):return
	if capture_sources122.is_empty():
		for source in CAPTURE_VIEW_SOURCES122:capture_sources122[source]=FileAccess.get_sha256(source)
	var already_hit = false
	for event in events:
		if str(event.get("type",""))=="hit":already_hit=true;break
	var payload = {"kind":"natural_rider_snapshot122_v1","index":number,"requested_time":requested,
		"time":elapsed,"model_time":model.time_elapsed,"phase":model.phase,
		"identity":support_row_meta122.duplicate(true),"had_natural_hit":already_hit,
		"fighters":model.fighters.duplicate(true),"view_sources":capture_sources122.duplicate(),
		"model_script":guard_factory122.resource_path,"model_sha256":FileAccess.get_sha256(guard_factory122.resource_path)}
	check(value_only122(payload),"Capture contains object/unsupported recursive data")
	if not value_only122(payload):return
	for fighter in payload.fighters:
		check(fighter.has("_body_pose115"),"Natural capture lacks actual body pose")
	var output = FileAccess.open(destination,FileAccess.WRITE)
	check(output!=null,"Cannot write natural capture")
	if output==null:return
	output.store_var(payload,false)
	output.flush()
	var stored = output.get_error()==OK
	var length = output.get_position()
	output.close()
	check(stored and length>0,"Natural capture write failed")
	capture_records122.append({"file":destination,"sha256":FileAccess.get_sha256(destination),"bytes":length,
		"index":number,"requested_time":requested,"time":elapsed,"had_natural_hit":already_hit,
		"identity":support_row_meta122.duplicate(),"model_sha256":payload.model_sha256})

func write_report(report: Dictionary) -> bool:
	if bool(report.get("complete",false)):
		check(capture_records122.size()==CAPTURE_TIMES122.size(),"Not all natural capture times were reached")
		report.passed=failures.is_empty()
	report.natural_captures122={"driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_capture_candidate.gd"),
		"times":CAPTURE_TIMES122,"expected_count":CAPTURE_TIMES122.size(),"captures":capture_records122,
		"view_sources":capture_sources122,"objects_allowed":false,
		"scope":"Read-only fighter values including exact existing _body_pose115 at the first original post-step at/after each specified time, only trial side0 and swapped gait. No body reintegration, authored pose, extra controller call or forced pre-hit label. Separate GPU rendering is required; these binary files alone are not visual verification."}
	return super.write_report(report)
