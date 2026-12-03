extends "res://tests/test_guide087.gd"
## Retain the real course, delay, targets, continued matches and all assertions.
## Input positions are logical viewport coordinates: X=1340 is legal in the
## 1440-wide battlefield even when the physical window is 1280/960 pixels wide.
## A close-up can put the deliberate high aim above the HUD boundary. Issue the
## nearest accessible pointer instead, and report its DIFFERENT world height.
# Git checkouts may use CRLF or LF; only line endings are normalized for this guard.
const BASE_GUIDE_NORMALIZED_SHA123="96e37c01ebbf62489c6860727e8a204185840e1c19baf6dffdf5ca39214757af"
const POINTER_MARGIN123=4.0
const MAX_POINTER_RECORDS123=2048
var pointer_records123=0

func _initialize()->void:
	if FileAccess.get_file_as_string("res://tests/test_guide087.gd").replace("\r\n","\n").sha256_text()!=BASE_GUIDE_NORMALIZED_SHA123:
		push_error("GUIDE123 inherited course changed; review before running")
		quit(2);return
	call_deferred("run")

func record_pointer123(record:Dictionary)->void:
	if pointer_records123>=MAX_POINTER_RECORDS123:
		check(false,"Guide123 pointer log exceeded bounded budget");return
	var path=folder+"/pointer_inputs123.jsonl"
	var pointer_log:FileAccess
	if pointer_records123==0:
		if FileAccess.file_exists(path):check(false,"Guide123 pointer log already exists");return
		pointer_log=FileAccess.open(path,FileAccess.WRITE)
		if pointer_log==null:check(false,"Guide123 cannot open pointer log");return
		pointer_log.store_line(JSON.stringify({"kind":"protocol","base_guide_sha256":FileAccess.get_sha256("res://tests/test_guide087.gd"),
			"base_guide_normalized_sha256":FileAccess.get_file_as_string("res://tests/test_guide087.gd").replace("\r\n","\n").sha256_text(),
			"driver_sha256":FileAccess.get_sha256(get_script().resource_path),"model_sha256":FileAccess.get_sha256("res://scripts/core/joust_match.gd"),
			"scope":"Original real-time course and all completion criteria. Logical pointer clamped to actual combat rectangle with 4px margin; effective height acknowledged through real input. No camera, player pose, timing or outcome edits."}))
	else:
		if not FileAccess.file_exists(path):check(false,"Guide123 pointer log disappeared");return
		pointer_log=FileAccess.open(path,FileAccess.READ_WRITE)
		if pointer_log==null:check(false,"Guide123 cannot append pointer log");return
		pointer_log.seek_end()
	pointer_records123+=1
	record.index=pointer_records123
	pointer_log.store_line(JSON.stringify(record))
	pointer_log.close()

func aim_angle(angle: float) -> void:
	var battle=main.battle
	var fighter:Dictionary=battle.match_model.fighters[0]
	var target=Model.hand_position(fighter)+Vector2(150,sin(angle)*Model.lance_length(fighter))
	var requested:Vector2=battle.world.get_global_transform_with_canvas()*target
	# Preserve the original X-only accommodation; the old failure was Y<154,
	# not an illegal logical X. Then bound both axes to the real safe rectangle.
	var legacy=Vector2(clampf(requested.x,100,1340),requested.y)
	var safe:Rect2=battle.combat_safe_rect()
	var inset=safe.grow(-POINTER_MARGIN123)
	if not inset.has_area():check(false,"Guide123 combat rectangle has no accessible interior");return
	var point=Vector2(clampf(legacy.x,inset.position.x,inset.end.x),clampf(legacy.y,inset.position.y,inset.end.y))
	var inside=safe.has_point(point) and not battle._pointer_over_hud(point)
	check(inside,"Guide bot aim fell under HUD at step %d: %s" % [guide.step,str(point)])
	if not inside:return
	var effective_world:Vector2=battle.get_canvas_transform().affine_inverse()*point-battle.world.position
	var before_height=float(battle.pointer_height120)
	var event=InputEventMouseMotion.new()
	event.position=point;event.relative=Vector2(0,5)
	root.push_input(event,true)
	var accepted=bool(battle.pointer_height_valid120) and absf(float(battle.pointer_height120)-effective_world.y)<.001
	check(accepted,"Guide123 actual pointer height did not match the accessible coordinate at step %d" % guide.step)
	record_pointer123({"kind":"pointer","step":guide.step,"match":match_count,"pass":battle.match_model.pass_number,"phase":battle.match_model.phase,
		"simulation_time":battle.match_model.time_elapsed,"requested_screen_angle":angle,"requested_world_height":target.y,
		"requested_point":[requested.x,requested.y],"legacy_x_bounded_point":[legacy.x,legacy.y],"effective_point":[point.x,point.y],
		"safe_rect":[safe.position.x,safe.position.y,safe.size.x,safe.size.y],"margin":POINTER_MARGIN123,
		"clamped_x":point.x!=legacy.x,"clamped_y":point.y!=legacy.y,"effective_world_height":effective_world.y,
		"world_height_change":effective_world.y-target.y,"before_stored_height":before_height,"observed_stored_height":battle.pointer_height120,
		"observed_command":battle.pointer_aim,"accepted":accepted})
